import { apiBase } from './api'

/*
 * Passes a browser request on to the API server and its answer back, as they are: method, headers (cookie, Origin…),
 * body (JSON, uploads), status, Set-Cookie, and streamed answers (the live chat feed /chat-api/stream, files).
 * Used by src/app/(forward)/*. On a VPS, nginx can send these paths straight to the API instead (docs/DEPLOYMENT.md);
 * this keeps the site working on any hosting.
 */
const HOP = ['connection', 'keep-alive', 'transfer-encoding', 'upgrade', 'proxy-connection', 'te', 'trailer', 'host']

export async function forward(req: Request): Promise<Response> {
  const url = new URL(req.url)
  const headers = new Headers(req.headers)
  for (const h of HOP) headers.delete(h)
  // who asked, as the API sees it (the site's address, the visitor's IP)
  headers.set('x-forwarded-host', req.headers.get('x-forwarded-host') || url.host)
  headers.set('x-forwarded-proto', req.headers.get('x-forwarded-proto') || url.protocol.replace(':', ''))
  // plain answers between the two servers: compressed ones would have to be unpacked and their length fixed here
  headers.set('accept-encoding', 'identity')
  const hasBody = req.method !== 'GET' && req.method !== 'HEAD'
  let res: Response
  try {
    res = await fetch(apiBase() + url.pathname + url.search, {
      method: req.method,
      headers,
      body: hasBody ? req.body : undefined,
      // @ts-expect-error — Node's fetch needs this to send a streamed body (uploads)
      duplex: hasBody ? 'half' : undefined,
      redirect: 'manual',
      cache: 'no-store',
      signal: req.signal,   // the visitor left (closed the chat): stop the API's side too
    })
  } catch (e) {
    if (req.signal.aborted) return new Response(null, { status: 499 })
    console.error('[web] API unreachable for ' + url.pathname + ': ' + (e as Error).message)
    return Response.json({ error: 'Service unavailable' }, { status: 502 })
  }
  const out = new Headers()
  res.headers.forEach((v, k) => { if (k !== 'set-cookie' && k !== 'content-encoding' && !HOP.includes(k)) out.set(k, v) })
  for (const c of res.headers.getSetCookie()) out.append('set-cookie', c)
  return new Response(res.body, { status: res.status, statusText: res.statusText, headers: out })
}
