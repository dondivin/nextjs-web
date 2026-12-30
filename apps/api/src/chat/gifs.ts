import type { WireGif } from './data'

/*
 * GIFs come from KLIPY (docs.klipy.com). Its rules decide how this works:
 *  - the phone asks KLIPY itself and loads the files from KLIPY (no proxy, no copies kept): the server only gives the app
 *    the key (`config.gifs`), and keeps the address of a GIF that was sent;
 *  - so an address from anywhere else is refused: a message must not make other phones load a stranger's server.
 * `KLIPY_KEY` empty: no GIFs in the app.
 */
const HOST = /^static\d{0,2}\.klipy\.com$/

/** a GIF as a message carries it, or null */
export function cleanGif(v: unknown): WireGif | null {
  if (!v || typeof v !== 'object') return null
  const { url, w, h, title } = v as Record<string, unknown>
  if (typeof url !== 'string' || url.length > 600) return null
  let u: URL
  try { u = new URL(url) } catch { return null }
  if (u.protocol !== 'https:' || u.port || u.username || u.password || !HOST.test(u.hostname)) return null
  const side = (x: unknown) => (typeof x === 'number' && Number.isFinite(x) && x >= 1 && x <= 4000 ? Math.round(x) : 0)
  const width = side(w), height = side(h)
  if (!width || !height) return null
  const name = typeof title === 'string' ? title.replace(/\s+/g, ' ').trim().slice(0, 120) : ''
  return { url, w: width, h: height, ...(name ? { title: name } : {}) }
}

/** for the app's GET /chat-api/config */
export const gifConfig = () => {
  const key = (process.env.KLIPY_KEY || '').trim()
  return /^[\w-]{8,200}$/.test(key) ? { key } : null
}
