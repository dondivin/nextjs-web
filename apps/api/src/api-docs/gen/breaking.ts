/*
 * Compares two OpenAPI descriptions (the one on the base branch and the new one) and lists the changes that would break
 * an app already in people's hands — the mobile app can't be updated as fast as the server.
 *
 * Breaking (CI fails):
 *  - a call removed, or a new required query parameter;
 *  - a request: a new required field, a field's type changed, an allowed value removed;
 *  - an answer (and every shape it uses): a field removed, made optional, made nullable, or its type changed.
 * Only reported (safe for the generated Dart client): an answer that keeps some of its possible types (or a request that
 * takes one more), a new call, a new optional field, a new allowed value in an answer
 * (the Dart enums have an `unknown` value for that), a request field removed (the server ignores what it doesn't know).
 */
type S = Record<string, unknown> & { $ref?: string; type?: string | string[]; properties?: Record<string, S>; required?: string[]; items?: S; additionalProperties?: S | boolean; enum?: unknown[]; anyOf?: S[]; oneOf?: S[]; allOf?: S[] }
type Spec = { paths: Record<string, Record<string, { parameters?: { name?: string; in?: string; required?: boolean; $ref?: string }[]; requestBody?: { content: Record<string, { schema?: S }> }; responses?: Record<string, { content?: Record<string, { schema?: S }> }> }>>; components?: { schemas?: Record<string, S> } }
export type Change = { breaking: boolean; where: string; what: string }

const resolve = (spec: Spec, s: S | undefined): S | undefined => (s?.$ref ? spec.components?.schemas?.[s.$ref.split('/').pop() as string] : s)
const types = (s: S | undefined): string[] => {
  if (!s) return []
  if (s.anyOf) return [...new Set(s.anyOf.flatMap((x) => (x.type === 'null' ? ['null'] : x.$ref ? ['ref:' + x.$ref] : types(x))))].sort()
  if (s.$ref) return ['ref:' + s.$ref]
  return (Array.isArray(s.type) ? s.type : s.type ? [s.type] : []).slice().sort()
}
const nonNull = (s: S | undefined): S | undefined => (s?.anyOf ? s.anyOf.find((x) => x.type !== 'null') : s)

export function breakingChanges(base: Spec, next: Spec): Change[] {
  const out: Change[] = []
  const seen = new Set<string>()
  const add = (breaking: boolean, where: string, what: string) => out.push({ breaking, where, what })

  function compare(b: S | undefined, n: S | undefined, mode: 'req' | 'res', where: string) {
    const key = mode + '|' + JSON.stringify(b?.$ref || b) + '|' + JSON.stringify(n?.$ref || n)
    if (seen.has(key)) return
    seen.add(key)
    if (!b || !n) return
    const tb = types(b).filter((t) => !t.startsWith('ref:')), tn = types(n).filter((t) => !t.startsWith('ref:'))
    if (mode === 'res' && !tb.includes('null') && tn.includes('null')) add(true, where, 'can now be null')
    const pb = tb.filter((t) => t !== 'null'), pn = tn.filter((t) => t !== 'null')
    if (pb.length && pn.length && pb.join() !== pn.join()) add(!(mode === 'res' ? pn.every((t) => pb.includes(t)) : pb.every((t) => pn.includes(t))), where, `type ${pb.join('|')} → ${pn.join('|')}`)
    const rb = resolve(base, nonNull(b)), rn = resolve(next, nonNull(n))
    if (!rb || !rn) return
    if (Array.isArray(rb.enum) && Array.isArray(rn.enum)) {
      const removed = rb.enum.filter((v) => !rn.enum?.includes(v)), added = rn.enum.filter((v) => !rb.enum?.includes(v))
      if (removed.length) add(mode === 'req', where, `allowed values removed: ${removed.join(', ')}`)
      if (added.length) add(false, where, `new allowed values: ${added.join(', ')}`)
    }
    if (rb.properties || rn.properties) {
      const bp = rb.properties || {}, np = rn.properties || {}
      const breq = new Set(rb.required || []), nreq = new Set(rn.required || [])
      for (const k of Object.keys(bp)) {
        if (!(k in np)) { add(mode === 'res', `${where}.${k}`, 'field removed'); continue }
        if (mode === 'res' && breq.has(k) && !nreq.has(k)) add(true, `${where}.${k}`, 'now optional')
        if (mode === 'req' && !breq.has(k) && nreq.has(k)) add(true, `${where}.${k}`, 'now required')
        compare(bp[k], np[k], mode, `${where}.${k}`)
      }
      for (const k of Object.keys(np)) if (!(k in bp)) add(mode === 'req' && nreq.has(k), `${where}.${k}`, nreq.has(k) ? 'new required field' : 'new optional field')
    }
    if (rb.items || rn.items) compare(rb.items, rn.items, mode, where + '[]')
    if (typeof rb.additionalProperties === 'object' && typeof rn.additionalProperties === 'object') compare(rb.additionalProperties, rn.additionalProperties, mode, where + '{}')
    if (rb.oneOf && rn.oneOf) {
      const nb = new Set(rb.oneOf.map((x) => x.$ref)), nn = new Set(rn.oneOf.map((x) => x.$ref))
      for (const r of nb) if (!nn.has(r)) add(true, where, `variant removed: ${r}`)
      for (const r of nn) if (!nb.has(r)) add(false, where, `new variant: ${r}`)
      for (const r of nb) if (nn.has(r)) compare({ $ref: r }, { $ref: r }, mode, `${where}<${String(r).split('/').pop()}>`)
    }
  }

  for (const [path, ops] of Object.entries(base.paths)) {
    for (const [method, op] of Object.entries(ops)) {
      const where = `${method.toUpperCase()} ${path}`
      const nop = next.paths[path]?.[method]
      if (!nop) { add(true, where, 'call removed'); continue }
      const bq = new Map((op.parameters || []).filter((p) => p.in === 'query').map((p) => [p.name, p]))
      for (const p of (nop.parameters || []).filter((x) => x.in === 'query')) if (p.required && !bq.get(p.name)?.required) add(true, `${where} ?${p.name}`, 'new required query parameter')
      for (const [type, c] of Object.entries(op.requestBody?.content || {})) compare(c.schema, nop.requestBody?.content?.[type]?.schema, 'req', `${where} body`)
      compare(op.responses?.['200']?.content?.['application/json']?.schema, nop.responses?.['200']?.content?.['application/json']?.schema, 'res', `${where} answer`)
      const ev = op.responses?.['200']?.content?.['text/event-stream']?.schema
      if (ev) compare(ev, nop.responses?.['200']?.content?.['text/event-stream']?.schema, 'res', `${where} event`)
    }
  }
  for (const [path, ops] of Object.entries(next.paths)) for (const method of Object.keys(ops)) if (!base.paths[path]?.[method]) add(false, `${method.toUpperCase()} ${path}`, 'new call')
  return out
}
