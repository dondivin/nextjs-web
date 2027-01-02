/*
 * The mobile app's API client, generated from the OpenAPI description (the foundations rule: never hand-written).
 * Writes two Dart files into apps/mobile/lib/services/api/generated/:
 *   api_models.g.dart  one class per shape (fromJson / toJson), enums with an `unknown` value (new server values don't
 *                      break the app), the stream events as a sealed class ApiStreamEvent (switch on it)
 *   api_client.g.dart  OcApi: one method per call, over an OcTransport the app implements once (base URL, token, errors)
 * No package is needed by the generated code itself (only dart:core). Regenerate with `pnpm api:docs`; CI checks it is current.
 */
type S = Record<string, unknown> & { $ref?: string; type?: string | string[]; properties?: Record<string, S>; required?: string[]; items?: S; additionalProperties?: S | boolean; enum?: string[]; anyOf?: S[]; oneOf?: S[]; const?: unknown; description?: string; format?: string; discriminator?: { propertyName: string; mapping: Record<string, string> } }
type Param = { name?: string; in?: string; required?: boolean; schema?: S; $ref?: string }
type Op = { operationId: string; summary?: string; tags?: string[]; parameters?: Param[]; requestBody?: { content: Record<string, { schema?: S }> }; responses?: Record<string, { content?: Record<string, { schema?: S }> }> }
type Spec = { paths: Record<string, Record<string, Op>>; components: { schemas: Record<string, S> } }

const RESERVED = new Set(['assert', 'break', 'case', 'catch', 'class', 'const', 'continue', 'default', 'do', 'else', 'enum', 'extends', 'false', 'final', 'finally', 'for', 'if', 'in', 'is', 'new', 'null', 'rethrow', 'return', 'super', 'switch', 'this', 'throw', 'true', 'try', 'var', 'void', 'with', 'while', 'as', 'hashCode', 'runtimeType', 'toString', 'toJson'])
const pascal = (s: string) => s.replace(/[^A-Za-z0-9]+(.)/g, (_, c: string) => c.toUpperCase()).replace(/^./, (c) => c.toUpperCase())
const camel = (s: string) => { const p = pascal(s); return p.charAt(0).toLowerCase() + p.slice(1) }
const field = (k: string) => { const c = camel(k); return RESERVED.has(c) ? c + 'Value' : c }
const enumValue = (v: string) => { const c = camel(v) || 'empty'; const n = /^\d/.test(c) ? 'v' + c : c; return RESERVED.has(n) || n === 'unknown' || n === 'values' || n === 'index' || n === 'name' ? n + 'Value' : n }
const doc = (d?: string, indent = '') => (d ? d.split('\n').map((l) => `${indent}/// ${l}`).join('\n') + '\n' : '')
const q = (s: string) => `'${s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`

/** Lists of values used in several shapes, by the name the app knows them by (else: the first shape that has them). */
const ENUM_NAMES: Record<string, string> = { 'group|channel': 'GroupKind' }

/** Skip the website-only calls and the stream (the live service reads it with ApiStreamEvent). */
const SKIP_TAGS = new Set(['Website data'])

export function dartClient(spec: Spec) {
  const comps = spec.components.schemas
  const classes: string[] = []
  const enums = new Map<string, { name: string; values: string[]; description?: string }>()   // signature → enum
  const made = new Set<string>()
  const eventBase = new Map<string, string>()   // component name → sealed parent
  for (const [name, s] of Object.entries(comps)) if (s.oneOf && s.discriminator) for (const r of s.oneOf) eventBase.set((r.$ref as string).split('/').pop() as string, name)

  const compName = (ref: string) => ref.split('/').pop() as string
  const isNullable = (s: S): boolean => (Array.isArray(s.type) && s.type.includes('null')) || (!!s.anyOf && s.anyOf.some((x) => x.type === 'null'))
  const nonNull = (s: S): S => (s.anyOf ? (s.anyOf.find((x) => x.type !== 'null') as S) : Array.isArray(s.type) ? { ...s, type: s.type.filter((t) => t !== 'null').length === 1 ? s.type.filter((t) => t !== 'null')[0] : s.type.filter((t) => t !== 'null') } : s)
  /** a component that is just a map / array / nullable object is used inline (Dart has no need for a name) */
  const deref = (s: S): { s: S; nullable: boolean; named?: string } => {
    if (s.$ref) {
      const n = compName(s.$ref), c = comps[n]
      if (!c) throw new Error('dart: unknown schema ' + n)
      if (c.type === 'object' && c.properties) return { s: c, nullable: false, named: n }
      if (c.oneOf) return { s: c, nullable: false, named: n }
      if (isNullable(c)) { const inner = nonNull(c); return inner.type === 'object' && inner.properties ? { s: inner, nullable: true, named: n } : { s: inner, nullable: true } }
      return deref(c)
    }
    if (isNullable(s)) { const d = deref(nonNull(s)); return { ...d, nullable: true } }
    return { s, nullable: false }
  }

  function enumFor(values: string[], hint: string, description?: string) {
    const sig = values.join('|')
    if (!enums.has(sig)) enums.set(sig, { name: 'Api' + (ENUM_NAMES[sig] ?? hint), values, description })
    return (enums.get(sig) as { name: string }).name
  }

  /** the Dart type of a schema (making classes / enums for inline shapes, named after `hint`) */
  function typeOf(s0: S, hint: string): string {
    const { s, nullable, named } = deref(s0)
    const t = named ? (ensureClass(named), 'Api' + named) : baseType(s, hint)
    return nullable && t !== 'Object?' ? t + '?' : t
  }
  function baseType(s: S, hint: string): string {
    if (Array.isArray(s.type)) return 'Object?'
    if (s.enum && s.type === 'string') return enumFor(s.enum, hint, s.description)
    if (s.type === 'string') return 'String'
    if (s.type === 'integer') return 'int'
    if (s.type === 'number') return 'double'
    if (s.type === 'boolean') return 'bool'
    if (s.type === 'array') return `List<${typeOf(s.items as S, hint + 'Item')}>`
    if (s.type === 'object' && s.properties) { const n = hint; makeClass(n, s); return 'Api' + n }
    if (s.type === 'object' && typeof s.additionalProperties === 'object') return `Map<String, ${typeOf(s.additionalProperties, hint + 'Value')}>`
    if (s.type === 'object') return 'Map<String, Object?>'
    return 'Object?'
  }

  /** Dart expression reading `src` (an Object?) as the schema's type */
  function fromJson(s0: S, src: string, hint: string): string {
    const { s, nullable, named } = deref(s0)
    const wrap = (e: string) => (nullable ? `${src} == null ? null : ${e}` : e)
    if (named) return wrap(`Api${named}.fromJson(${src} as Map<String, Object?>)`)
    if (Array.isArray(s.type)) return src
    if (s.enum && s.type === 'string') return wrap(`${enumFor(s.enum, hint, s.description)}.fromJson(${src} as String)`)
    if (s.type === 'string') return wrap(`${src} as String`)
    if (s.type === 'integer') return wrap(`(${src} as num).toInt()`)
    if (s.type === 'number') return wrap(`(${src} as num).toDouble()`)
    if (s.type === 'boolean') return wrap(`${src} as bool`)
    if (s.type === 'array') return wrap(`(${src} as List<Object?>).map((e) => ${fromJson(s.items as S, 'e', hint + 'Item')}).toList()`)
    if (s.type === 'object' && s.properties) return wrap(`Api${hint}.fromJson(${src} as Map<String, Object?>)`)
    if (s.type === 'object' && typeof s.additionalProperties === 'object') return wrap(`(${src} as Map<String, Object?>).map((k, v) => MapEntry(k, ${fromJson(s.additionalProperties, 'v', hint + 'Value')}))`)
    if (s.type === 'object') return wrap(`Map<String, Object?>.from(${src} as Map)`)
    return src
  }
  /** Dart expression writing `v` back to JSON (`present`: v is known not to be null here) */
  function toJson(s0: S, v: string, hint: string, present = false): string {
    const { s, nullable, named } = deref(s0)
    const n = nullable && !present ? '?' : ''
    if (named) return `${v}${n}.toJson()`
    if (s.enum && s.type === 'string') return `${v}${n}.wire`
    if (s.type === 'array') { const inner = toJson(s.items as S, 'e', hint + 'Item'); return inner === 'e' ? v : `${v}${n}.map((e) => ${inner}).toList()` }
    if (s.type === 'object' && s.properties) return `${v}${n}.toJson()`
    if (s.type === 'object' && typeof s.additionalProperties === 'object') { const inner = toJson(s.additionalProperties, 'e', hint + 'Value'); return inner === 'e' ? v : `${v}${n}.map((k, e) => MapEntry(k, ${inner}))` }
    return v
  }

  function ensureClass(name: string) {
    if (made.has(name)) return
    const c = comps[name]
    if (c.oneOf && c.discriminator) { made.add(name); makeSealed(name, c); return }
    makeClass(name, isNullable(c) ? nonNull(c) : c)
  }

  function makeSealed(name: string, s: S) {
    const prop = (s.discriminator as { propertyName: string }).propertyName
    const cases = Object.entries((s.discriminator as { mapping: Record<string, string> }).mapping).map(([v, r]) => { ensureClass(compName(r)); return `      ${q(v)} => Api${compName(r)}.fromJson(json),` })
    classes.push(`${doc(s.description)}sealed class Api${name} {
  const Api${name}();
  factory Api${name}.fromJson(Map<String, Object?> json) => switch (json[${q(prop)}]) {
${cases.join('\n')}
      _ => ApiUnknown${name}(json),
    };
  Map<String, Object?> toJson();
}

/// A ${name} of a type this app doesn't know yet (sent by a newer server): ignore it.
final class ApiUnknown${name} extends Api${name} {
  const ApiUnknown${name}(this.json);
  final Map<String, Object?> json;
  @override
  Map<String, Object?> toJson() => json;
}
`)
  }

  function makeClass(name: string, s: S) {
    if (made.has(name)) return
    made.add(name)
    const props = Object.entries(s.properties || {})
    const req = new Set(s.required || [])
    const parent = eventBase.get(name)
    const fields: { key: string; dart: string; type: string; schema: S; optional: boolean; constValue?: unknown; description?: string }[] = []
    for (const [key, ps] of props) {
      if (ps.const !== undefined) { fields.push({ key, dart: field(key), type: '', schema: ps, optional: false, constValue: ps.const }); continue }
      const optional = !req.has(key)
      let type = typeOf(ps, name + pascal(key))
      if (optional && !type.endsWith('?')) type += '?'
      fields.push({ key, dart: field(key), type, schema: ps, optional, description: ps.description })
    }
    const real = fields.filter((f) => f.constValue === undefined)
    const ctor = real.length ? `{${real.map((f) => (f.type.endsWith('?') ? `this.${f.dart}` : `required this.${f.dart}`)).join(', ')}}` : ''
    const decl = real.map((f) => `${doc(f.description, '  ')}  final ${f.type} ${f.dart};`).join('\n')
    const read = real.map((f) => {
      const src = `json[${q(f.key)}]`
      const e = fromJson(f.schema, src, name + pascal(f.key))
      if (f.type.endsWith('?')) return `      ${f.dart}: ${e.startsWith(src + ' == null') ? e : `${src} == null ? null : ${e}`},`
      return `      ${f.dart}: ${e.replace(src, `_req(json, ${q(f.key)}, ${q('Api' + name)})`)},`
    }).join('\n')
    const write = fields.map((f) => {
      if (f.constValue !== undefined) return `        ${q(f.key)}: ${typeof f.constValue === 'string' ? q(f.constValue) : String(f.constValue)},`
      const e = toJson(f.schema, f.dart, name + pascal(f.key))
      // required keys are always written, null included (the server always sends them: `reply: null`, `agent: null`)
      if (!f.type.endsWith('?') || !f.optional) return `        ${q(f.key)}: ${e},`
      const set = toJson(f.schema, f.dart + '!', name + pascal(f.key), true)
      return `        if (${f.dart} != null) ${q(f.key)}: ${set === f.dart + '!' ? f.dart : set},`
    }).join('\n')
    classes.push(`${doc(s.description)}${parent ? 'final ' : ''}class Api${name}${parent ? ` extends Api${parent}` : ''} {
  const Api${name}(${ctor});

  factory Api${name}.fromJson(Map<String, Object?> json) => Api${name}(
${read}
      );

${decl}
${decl ? '\n' : ''}${parent ? '  @override\n' : ''}  Map<String, Object?> toJson() => {
${write}
      };
}
`)
  }

  // ---- every named shape
  for (const name of Object.keys(comps)) if (!name.endsWith('Form')) {
    const c = comps[name]
    if ((c.type === 'object' && c.properties) || c.oneOf || (isNullable(c) && nonNull(c).properties)) ensureClass(name)
  }

  // ---- the calls
  const methods: string[] = []
  for (const [path, ops] of Object.entries(spec.paths)) {
    for (const [method, op] of Object.entries(ops)) {
      if (op.tags?.some((t) => SKIP_TAGS.has(t)) || op.operationId === 'stream') continue
      const m = op.operationId
      const ok = op.responses?.['200']?.content?.['application/json']?.schema
      const okName = ok?.$ref ? compName(ok.$ref) : null
      const okSchema = okName ? comps[okName] : ok
      const onlyOk = okSchema?.properties && Object.keys(okSchema.properties).every((k) => k === 'ok')
      const ret = !ok ? 'Map<String, Object?>' : onlyOk ? 'void' : okName ? (ensureClass(okName), 'Api' + okName) : typeOf(ok, pascal(m) + 'Answer')
      const parse = (e: string) => (ret === 'void' ? `await ${e};` : ret === 'Map<String, Object?>' ? `return ${e};` : /^Api\w+$/.test(ret) ? `return ${ret}.fromJson(await ${e});` : `return ${fromJson(ok as S, `await ${e}`, pascal(m) + 'Answer')};`)
      const summary = doc(`${op.summary || m}\n\n\`${method.toUpperCase()} ${path}\``, '  ')
      const app = (op.parameters || []).some((p) => p.$ref?.endsWith('/client'))
      const content = op.requestBody?.content || {}
      if (method === 'get') {
        const qs = (op.parameters || []).filter((p) => p.in === 'query')
        const args = qs.map((p) => `${p.required ? 'required ' : ''}${p.schema?.type === 'integer' ? 'int' : 'String'}${p.required ? '' : '?'} ${field(p.name as string)}`)
        const map = qs.map((p) => (p.required ? `${q(p.name as string)}: ${p.schema?.type === 'integer' ? `'\${${field(p.name as string)}}'` : field(p.name as string)}` : `if (${field(p.name as string)} != null) ${q(p.name as string)}: ${p.schema?.type === 'integer' ? `'\${${field(p.name as string)}}'` : field(p.name as string)}`))
        methods.push(`${summary}  Future<${ret}> ${m}(${args.length ? `{${args.join(', ')}}` : ''}) async {
    ${parse(`_t.get(${q(path)}, {${map.join(', ')}})`)}
  }
`)
      } else if (content['multipart/form-data']) {
        const fs = comps[compName(content['multipart/form-data'].schema?.$ref as string)]
        const req = new Set(fs.required || [])
        const props = Object.entries(fs.properties || {})
        const args = props.map(([k, p]) => `${req.has(k) ? 'required ' : ''}${p.format === 'binary' ? 'OcUpload' : 'String'}${req.has(k) ? '' : '?'} ${field(k)}`)
        const fields = props.filter(([, p]) => p.format !== 'binary').map(([k]) => (req.has(k) ? `${q(k)}: ${field(k)}` : `if (${field(k)} != null) ${q(k)}: ${field(k)}`))
        const files = props.filter(([, p]) => p.format === 'binary').map(([k]) => (req.has(k) ? `${q(k)}: ${field(k)}` : `if (${field(k)} != null) ${q(k)}: ${field(k)}`))
        methods.push(`${summary}  Future<${ret}> ${m}({${args.join(', ')}}) async {
    ${parse(`_t.postForm(${q(path)}, {${fields.join(', ')}}, {${files.join(', ')}})`)}
  }
`)
      } else {
        const inRef = content['application/json']?.schema?.$ref
        const inName = inRef ? compName(inRef) : null
        const hasFields = inName && Object.keys(comps[inName].properties || {}).length > 0
        if (hasFields) ensureClass(inName as string)
        methods.push(`${summary}  Future<${ret}> ${m}(${hasFields ? `Api${inName} input` : ''}) async {
    ${parse(`_t.postJson(${q(path)}, ${hasFields ? 'input.toJson()' : 'const {}'}${app ? ', app: true' : ''})`)}
  }
`)
      }
    }
  }

  const enumCode = [...enums.values()].map((e) => `${doc(e.description)}enum ${e.name} {
${e.values.map((v) => `  ${enumValue(v)}(${q(v)}),`).join('\n')}
  /// A value this app doesn't know yet (sent by a newer server).
  unknown('');

  const ${e.name}(this.wire);
  final String wire;
  static ${e.name} fromJson(String v) => values.firstWhere((e) => e.wire == v, orElse: () => unknown);
}
`).join('\n')

  const header = (what: string) => `// GENERATED by \`pnpm api:docs\` (apps/api/src/api-docs/gen/dart.ts) from the OpenAPI description of the TalkBie API.
// Do not edit: change the API description and generate again. ${what}
// ignore_for_file: type=lint
`
  const models = `${header('Shapes of the API (docs/CHAT-MOBILE-API.md §6).')}
Object _req(Map<String, Object?> json, String key, String type) {
  final v = json[key];
  if (v == null) throw FormatException('$type: missing "$key"');
  return v;
}

${enumCode}
${classes.join('\n')}`
  const client = `${header('Calls of the API: one method each.')}
import 'api_models.g.dart';

/// A file to upload (picture, voice message, photo).
class OcUpload {
  const OcUpload({required this.bytes, required this.filename, this.contentType});
  final List<int> bytes;
  final String filename;
  final String? contentType;
}

/// How calls reach the server. The app implements it once (lib/services/api/): base URL, the token
/// ("Authorization: JWT <token>"), x-oc-locale, x-oc-client: app when [app], and turning an error answer
/// ({ error } with a status ≠ 200) into an exception. Each method returns the answer's JSON object.
abstract interface class OcTransport {
  Future<Map<String, Object?>> postJson(String path, Map<String, Object?> body, {bool app = false});
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files);
  Future<Map<String, Object?>> get(String path, Map<String, String> query);
}

/// Every call of the TalkBie API. The live stream (\`GET \${OcApi.streamPath}\`) is read by the live service:
/// each \`data:\` line is an [ApiStreamEvent].
class OcApi {
  OcApi(this._t);
  final OcTransport _t;

  static const streamPath = '/chat-api/stream';

${methods.join('\n')}}
`
  return { 'api_models.g.dart': models, 'api_client.g.dart': client }
}
