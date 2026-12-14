import { ACTIONS, SPECIAL_ACTIONS } from '@/chat/actions'
import { undocumented } from './openapi'

/** The API docs (GET /docs) are on unless API_DOCS=off (e.g. to hide them in production). */
export const docsEnabled = () => !/^(off|false|0|no)$/i.test((process.env.API_DOCS || '').trim())

/** The public address the docs' "Try it out" calls go to (the API's own). */
export function docsServer(req: Request) {
  const env = (process.env.API_PUBLIC_URL || process.env.NEXT_PUBLIC_SERVER_URL || '').replace(/\/+$/, '')
  if (env) return env
  const h = req.headers, host = h.get('x-forwarded-host') || h.get('host') || 'localhost:3000'
  return `${(h.get('x-forwarded-proto') || (/^(localhost|127\.)/.test(host) ? 'http' : 'https')).split(',')[0]}://${host}`
}

let warned = false
/** In development: say once which server actions the docs forgot. */
export function checkDocs() {
  if (warned || process.env.NODE_ENV === 'production') return
  warned = true
  const missing = undocumented([...Object.keys(ACTIONS), ...SPECIAL_ACTIONS])
  if (missing.length) console.warn('[docs] actions missing from src/api-docs/openapi.ts: ' + missing.join(', '))
}
