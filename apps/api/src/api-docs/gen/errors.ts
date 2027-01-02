/*
 * Reads the errors each chat action can answer, straight from the code, so the API description never drifts from it.
 *
 * Every refusal in the chat is `throw new ChatError(ctx.t('<key>', …), <status>)` in src/chat/service.ts (status 400 when
 * omitted). For each action this follows the calls inside that file (action → its helpers → their helpers…) and collects
 * every (status, key) it can reach. Keys are given with their English text (src/i18n/strings.ts).
 * Output: src/api-docs/errors.gen.ts (written by `pnpm api:docs`, checked by `pnpm api:check`).
 */

export type DocError = { status: number; key: string; text: string; json?: boolean; forms?: boolean }

/** the route's own answers (src/app/chat-api/[action]/route.ts), besides the actions' errors */
export const ROUTE_ERRORS: DocError[] = [
  { status: 400, key: 'Bad request', text: 'the body is not valid JSON', json: true },
  { status: 415, key: 'Unsupported content type', text: 'send content-type: application/json', json: true },
  { status: 403, key: 'Forbidden', text: 'an upload from another website (Origin header)', forms: true },
  { status: 500, key: 'auth.err.generic', text: '', json: true, forms: true },
]

/** action name → the function in src/chat/service.ts that runs it (the route's own ones; the rest come from src/chat/actions.ts) */
export const ROUTE_ACTIONS: Record<string, string> = {
  signup: 'signUp', login: 'logIn', reset: 'resetPassword', refresh: 'refreshToken', logout: 'endSession',
  avatar: 'uploadAvatar', image: 'sendImage', voice: 'sendVoice', sticker: 'addSticker', 'room-photo': 'roomPhoto',
}
/** what the upload route answers when the file itself can't be read */
const UPLOAD_FALLBACK: Record<string, string> = { voice: 'chat.err.voiceType', avatar: 'auth.err.photoType', image: 'auth.err.photoType', sticker: 'auth.err.photoType', 'room-photo': 'auth.err.photoType' }

type Fn = { name: string; body: string }

/** top-level functions of a TypeScript file: `function x(` / `async function x(` / `const x = (…) =>` */
function functionsOf(src: string): Fn[] {
  const starts: { name: string; at: number }[] = []
  const re = /^(?:export\s+)?(?:async\s+)?function\s+(\w+)|^(?:export\s+)?const\s+(\w+)\s*=\s*(?:async\s*)?\(/gm
  for (let m; (m = re.exec(src)); ) starts.push({ name: m[1] || m[2], at: m.index })
  return starts.map((s, i) => ({ name: s.name, body: src.slice(s.at, i + 1 < starts.length ? starts[i + 1].at : src.length) }))
}

/** the text between the parenthesis at `open` and its match */
function balanced(s: string, open: number) {
  let depth = 0
  for (let i = open; i < s.length; i++) {
    const c = s[i]
    if (c === "'" || c === '"' || c === '`') { const q = c; i++; while (i < s.length && s[i] !== q) { if (s[i] === '\\') i++; i++ } continue }
    if (c === '(') depth++
    else if (c === ')') { depth--; if (depth === 0) return s.slice(open + 1, i) }
  }
  return s.slice(open + 1)
}
/** split on commas that are not inside brackets or strings */
function topLevelArgs(s: string) {
  const out: string[] = []
  let depth = 0, cur = ''
  for (let i = 0; i < s.length; i++) {
    const c = s[i]
    if (c === "'" || c === '"' || c === '`') { const q = c; let j = i + 1; while (j < s.length && s[j] !== q) { if (s[j] === '\\') j++; j++ } cur += s.slice(i, j + 1); i = j; continue }
    if ('([{'.includes(c)) depth++
    if (')]}'.includes(c)) depth--
    if (c === ',' && depth === 0) { out.push(cur.trim()); cur = '' } else cur += c
  }
  if (cur.trim()) out.push(cur.trim())
  return out
}

/** keys a helper hands back as its answer (`return t('rule.noLinks')`), for errors thrown from a variable: `throw new ChatError(problem)` */
const returnedKeys = (body: string) => [...body.matchAll(/return\s+(?:ctx\.)?t\('([\w.-]+)'/g)].map((m) => m[1])

function directErrors(body: string, strings: Record<string, string>, calleeKeys: string[] = []) {
  const found: { status: number; key: string }[] = []
  const re = /new ChatError\(/g
  for (let m; (m = re.exec(body)); ) {
    const args = topLevelArgs(balanced(body, m.index + m[0].length - 1))
    const status = args[1] && /^\d{3}$/.test(args[1]) ? Number(args[1]) : 400
    const keys = [...args[0].matchAll(/'([a-z][\w-]*(?:\.[\w-]+)+\.?)'/g)].map((k) => k[1])
    if (!keys.length) {
      if (calleeKeys.length) for (const k of calleeKeys) found.push({ status, key: k })
      else found.push({ status, key: '(several)' })
      continue
    }
    for (const k of keys) {
      if (k.endsWith('.')) for (const full of Object.keys(strings).filter((x) => x.startsWith(k))) found.push({ status, key: full })   // 'rooms.err.q.' + code
      else found.push({ status, key: k })
    }
  }
  return found
}

export function actionErrors(serviceSrc: string, actionsSrc: string, strings: Record<string, string>) {
  const fns = functionsOf(serviceSrc)
  const byName = new Map(fns.map((f) => [f.name, f]))
  const calls = new Map(fns.map((f) => [f.name, [...new Set([...f.body.matchAll(/\b(\w+)\s*\(/g)].map((m) => m[1]).filter((n) => n !== f.name && byName.has(n)))]]))
  const reach = (start: string) => {
    const seen = new Set<string>(), todo = [start]
    while (todo.length) { const n = todo.pop() as string; if (seen.has(n)) continue; seen.add(n); todo.push(...(calls.get(n) || [])) }
    return seen
  }
  // action → function, from src/chat/actions.ts ("name: chat.fn" / "'name-x': chat.fn")
  const map: Record<string, string> = { ...ROUTE_ACTIONS }
  for (const m of actionsSrc.matchAll(/(?:'([\w-]+)'|\b([a-z]\w*)):\s*chat\.([a-z]\w*)/g)) map[m[1] || m[2]] = m[3]
  const out: Record<string, DocError[]> = {}
  for (const [action, fn] of Object.entries(map).sort(([a], [b]) => a.localeCompare(b))) {
    if (!byName.has(fn)) throw new Error(`api-docs: action "${action}" runs ${fn}(), which is not in src/chat/service.ts`)
    const all = [...reach(fn)].flatMap((n) => directErrors((byName.get(n) as Fn).body, strings, (calls.get(n) || []).flatMap((c) => returnedKeys((byName.get(c) as Fn).body))))
    if (UPLOAD_FALLBACK[action]) all.push({ status: 400, key: UPLOAD_FALLBACK[action] })
    const uniq = new Map<string, DocError>()
    for (const e of all) uniq.set(e.status + ' ' + e.key, { status: e.status, key: e.key, text: strings[e.key] || '' })
    out[action] = [...uniq.values()].sort((a, b) => a.status - b.status || a.key.localeCompare(b.key))
  }
  return out
}

export function errorsModule(errors: Record<string, DocError[]>) {
  const lines = [
    '/* GENERATED by `pnpm api:docs` from src/chat/service.ts (src/api-docs/gen/errors.ts). Do not edit: run it again after changing an error. */',
    "import type { DocError } from './gen/errors'",
    "export type { DocError } from './gen/errors'",
    "export { ROUTE_ERRORS as COMMON_ERRORS } from './gen/errors'",
    '',
    'export const ACTION_ERRORS: Record<string, DocError[]> = ' + JSON.stringify(errors, null, 2),
    '',
  ]
  return lines.join('\n')
}
