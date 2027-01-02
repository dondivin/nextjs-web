/*
 * Link previews: the title, description, site name and a small picture of a web page, fetched by the server (never by
 * the people in the chat, so the site doesn't learn their address) and kept a day in `link-previews`.
 *  - `link-preview` {url}: the composer asks while typing (also for end-to-end encrypted chats: the phone then puts the
 *    preview inside the sealed message; the server sees the address, as the person chose to preview it);
 *  - `send` with `preview: "<url>"` (the url must be in the text): the message carries the preview.
 *
 * The fetch is made safe against reaching the server's own network (SSRF):
 *  - http / https only, ports 80 and 443 only, no user:password in the address;
 *  - every address the name resolves to is checked at connection time (the connection uses the checked address, so a
 *    DNS answer can't change in between): private, loopback, link-local, multicast, carrier NAT, documentation and
 *    reserved ranges are refused, IPv4 and IPv6 (and IPv4 inside IPv6);
 *  - at most 3 redirects, each checked the same way; 7 s for the page, 6 s for its picture; HTML only; read up to the
 *    end of its <head>, at most 1.5 MB once unpacked (YouTube has its tags after 800 KB); the picture: 4 MB;
 *  - the picture is re-encoded (sharp) to a small WebP kept inside the preview: no address of it is passed on.
 */
import type { Payload } from 'payload'
import http from 'http'
import https from 'https'
import zlib from 'zlib'
import { BlockList, isIP } from 'net'
import { lookup as dnsLookup } from 'dns'
import sharp from 'sharp'
import type { LinkPreview } from './data'
import { unsafeHost } from './link-safety'
import { holdsLink } from './links'
import { perMinute } from './rate'
import { ChatError, type Ctx } from './service'

const TIMEOUT_MS = 7000
const PICTURE_TIMEOUT_MS = 6000
const HTML_MAX = 1536 * 1024
const IMAGE_MAX = 4 * 1024 * 1024
const REDIRECTS = 3
const PICTURE_MAX = 40 * 1024   // it travels inside the message (a sealed message holds at most 96 KB)
const PICTURE_SIZES = [[640, 62], [480, 55], [320, 50]] as const
const KEEP_MS = 24 * 3600e3
const KEEP_FAILED_MS = 10 * 60e3   // a page that gave nothing is tried again after 10 minutes
const UA = 'Mozilla/5.0 (compatible; TalkBiePreview/1.0)'

// two lists: in one list, the IPv6 rule for IPv4-mapped addresses (::ffff:0:0/96) would match every IPv4 address
const blocked = new BlockList(), blocked6 = new BlockList()
for (const [net, bits] of [
  ['0.0.0.0', 8], ['10.0.0.0', 8], ['100.64.0.0', 10], ['127.0.0.0', 8], ['169.254.0.0', 16], ['172.16.0.0', 12],
  ['192.0.0.0', 24], ['192.0.2.0', 24], ['192.88.99.0', 24], ['192.168.0.0', 16], ['198.18.0.0', 15], ['198.51.100.0', 24],
  ['203.0.113.0', 24], ['224.0.0.0', 4], ['240.0.0.0', 4],
] as const) blocked.addSubnet(net, bits, 'ipv4')
for (const [net, bits] of [
  ['::', 128], ['::1', 128], ['::ffff:0:0', 96], ['64:ff9b::', 96], ['64:ff9b:1::', 48], ['100::', 64], ['2001::', 23],
  ['2001:db8::', 32], ['2002::', 16], ['fc00::', 7], ['fe80::', 10], ['fec0::', 10], ['ff00::', 8],
] as const) blocked6.addSubnet(net, bits, 'ipv6')

/** may the server connect to this address? */
export function publicAddress(ip: string) {
  const v = isIP(ip)
  if (!v) return false
  if (v === 6) {
    const m = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(ip)   // IPv4 inside IPv6
    if (m) return !blocked.check(m[1], 'ipv4')
    return !blocked6.check(ip, 'ipv6')
  }
  return !blocked.check(ip, 'ipv4')
}

/** DNS lookup that refuses non-public addresses (used by the connection itself) */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
function safeLookup(host: string, opts: any, cb: any) {
  dnsLookup(host, { ...opts, all: true }, (err, list) => {
    if (err) return cb(err)
    const all = (Array.isArray(list) ? list : [list]) as { address: string; family: number }[]
    const ok = all.filter((a) => publicAddress(a.address))
    if (!ok.length || ok.length !== all.length) return cb(Object.assign(new Error('blocked address'), { code: 'EBLOCKED' }))
    if (opts && opts.all) return cb(null, ok)
    cb(null, ok[0].address, ok[0].family)
  })
}

/** an address we may fetch: http(s), port 80 / 443, a host name or a public IP, no credentials; null otherwise */
export function cleanUrl(raw: unknown): URL | null {
  if (typeof raw !== 'string' || raw.length > 2000) return null
  let u: URL
  try { u = new URL(raw.trim()) } catch { return null }
  if (u.protocol !== 'http:' && u.protocol !== 'https:') return null
  if (u.username || u.password) return null
  if (u.port && !((u.protocol === 'http:' && u.port === '80') || (u.protocol === 'https:' && u.port === '443'))) return null
  const host = u.hostname.replace(/^\[|\]$/g, '')
  if (!host || host === 'localhost' || host.endsWith('.localhost') || host.endsWith('.local') || host.endsWith('.internal')) return null
  if (isIP(host) && !publicAddress(host)) return null
  if (!isIP(host) && !host.includes('.')) return null
  u.hash = ''
  return u
}

type Got = { status: number; type: string; body: Buffer; url: URL }
/** one GET, no redirect following, at most `max` bytes unpacked; `until`: stop once this text went by (the rest is not read) */
function getOnce(u: URL, max: number, accept: string, deadline: number, until?: string): Promise<Got & { location?: string }> {
  return new Promise((resolve, reject) => {
    const left = deadline - Date.now()
    if (left <= 0) return reject(new Error('timeout'))
    const mod = u.protocol === 'https:' ? https : http
    const req = mod.request(u, { method: 'GET', lookup: safeLookup as never, headers: { 'user-agent': UA, accept, 'accept-language': 'en,fr;q=0.8', 'accept-encoding': 'gzip, br' }, timeout: left }, (res) => {
      const status = res.statusCode || 0
      const type = String(res.headers['content-type'] || '').split(';')[0].trim().toLowerCase()
      if (status >= 300 && status < 400) { res.resume(); return resolve({ status, type, body: Buffer.alloc(0), url: u, location: String(res.headers.location || '') }) }
      const parts: Buffer[] = []
      let n = 0, tail = '', over = false
      const enc = String(res.headers['content-encoding'] || '').toLowerCase()
      const src = enc === 'gzip' || enc === 'x-gzip' ? res.pipe(zlib.createGunzip()) : enc === 'br' ? res.pipe(zlib.createBrotliDecompress()) : res
      const done = () => {
        if (over) return
        over = true
        clearTimeout(timer)
        resolve({ status, type, body: Buffer.concat(parts).subarray(0, max), url: u })
        res.destroy()
      }
      const fail = (e: Error) => { if (!over) { over = true; clearTimeout(timer); res.destroy(); reject(e) } }
      // (the request's own timeout only counts silence: a page dripping slowly ends here)
      const timer = setTimeout(() => fail(new Error('timeout')), Math.max(1, deadline - Date.now()))
      src.on('data', (c: Buffer) => {
        if (over) return
        n += c.length; parts.push(c)
        if (n >= max) return done()
        if (!until) return
        const now = tail + c.toString('latin1').toLowerCase()
        if (now.includes(until)) return done()
        tail = now.slice(-until.length)
      })
      src.on('end', done)
      src.on('error', fail)
      res.on('error', fail)
    })
    req.on('timeout', () => req.destroy(new Error('timeout')))
    req.on('error', reject)
    req.end()
  })
}
/** the address is, or leads to, a known dangerous site (link-safety.ts) */
class Unsafe extends Error {}
async function safeGet(start: URL, max: number, accept: string, deadline: number, until?: string): Promise<Got> {
  let u = start
  for (let i = 0; i <= REDIRECTS; i++) {
    if (unsafeHost(u.hostname)) throw new Unsafe()
    const r = await getOnce(u, max, accept, deadline, until)
    if (!r.location) return r
    const next = cleanUrl(new URL(r.location, u).toString())
    if (!next) throw new Error('bad redirect')
    u = next
  }
  throw new Error('too many redirects')
}

const ENT: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', '#39': "'" }
const decode = (s: string) => s.replace(/&(#x[0-9a-f]+|#\d+|\w+);/gi, (m, e: string) => {
  if (e[0] === '#') { const c = e[1] === 'x' || e[1] === 'X' ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10); return c > 0 && c < 0x110000 ? String.fromCodePoint(c) : '' }
  return ENT[e.toLowerCase()] ?? m
})
// eslint-disable-next-line no-control-regex
const tidy = (s: string | undefined, max: number) => (s ? decode(s).replace(/[\u0000-\u001f\u007f‪-‮⁦-⁩]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max) : undefined) || undefined

/** the page's Open Graph / Twitter / plain tags */
export function parseHead(html: string) {
  const head = html.slice(0, HTML_MAX)
  const meta: Record<string, string> = {}
  for (const m of head.matchAll(/<meta\b[^>]*>/gi)) {
    const tag = m[0]
    const key = /\b(?:property|name)\s*=\s*["']([^"']+)["']/i.exec(tag)?.[1]?.toLowerCase()
    const val = /\bcontent\s*=\s*"([^"]*)"|\bcontent\s*=\s*'([^']*)'/i.exec(tag)
    if (key && val && !(key in meta)) meta[key] = val[1] ?? val[2] ?? ''
  }
  const title = meta['og:title'] || meta['twitter:title'] || /<title[^>]*>([^<]{1,500})<\/title>/i.exec(head)?.[1]
  return {
    title: tidy(title, 200),
    desc: tidy(meta['og:description'] || meta['twitter:description'] || meta['description'], 300),
    site: tidy(meta['og:site_name'], 80),
    image: meta['og:image:secure_url'] || meta['og:image'] || meta['twitter:image'] || meta['twitter:image:src'],
  }
}

async function smallPicture(src: string | undefined, base: URL, deadline: number) {
  if (!src) return undefined
  let u: URL | null
  try { u = cleanUrl(new URL(decode(src), base).toString()) } catch { u = null }
  if (!u) return undefined
  try {
    const r = await safeGet(u, IMAGE_MAX, 'image/*', deadline)
    if (r.status !== 200 || !r.type.startsWith('image/') || r.type === 'image/svg+xml' || r.body.length >= IMAGE_MAX) return undefined
    // wide enough for the full width of a bubble; a busy picture gets smaller until it fits in the message
    for (const [side, quality] of PICTURE_SIZES) {
      const { data, info } = await sharp(r.body, { limitInputPixels: 25_000_000, animated: false }).rotate().resize(side, side, { fit: 'inside', withoutEnlargement: true }).webp({ quality }).toBuffer({ resolveWithObject: true })
      if (data.length < PICTURE_MAX) return { image: 'data:image/webp;base64,' + data.toString('base64'), w: info.width, h: info.height }
    }
    return undefined
  } catch { return undefined }
}

/** fetch and read a page (no cache); null when it gives nothing to show */
export async function fetchPreview(u: URL): Promise<LinkPreview | null> {
  const deadline = Date.now() + TIMEOUT_MS
  const r = await safeGet(u, HTML_MAX, 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.1', deadline, '</head')
  if (r.status !== 200 || !(r.type === 'text/html' || r.type === 'application/xhtml+xml')) return null
  const h = parseHead(r.body.toString('utf8'))
  if (!h.title && !h.desc) return null
  const picture = await smallPicture(h.image, r.url, Date.now() + PICTURE_TIMEOUT_MS)
  return { url: u.toString(), title: h.title, desc: h.desc, site: h.site || r.url.hostname.replace(/^www\./, ''), ...(picture || {}) }
}

type Look = { preview: LinkPreview | null; unsafe?: boolean }
const inflight = new Map<string, Promise<Look>>()
/** a preview from the day's cache, else fetched now (one fetch per address at a time); null when there is none.
 *  `mayFetch`: asked only when the page must be fetched (one already in the cache costs nothing).
 *  `unsafe`: a known dangerous site, or an address that leads to one. */
export async function previewFor(payload: Payload, u: URL, mayFetch: () => boolean = () => true): Promise<Look> {
  if (unsafeHost(u.hostname)) return { preview: null, unsafe: true }
  const key = u.toString()
  const hit = await payload.find({ collection: 'link-previews', where: { url: { equals: key } }, limit: 1, depth: 0, overrideAccess: true })
  const row = hit.docs[0]
  if (row && Date.now() - Date.parse(String(row.fetchedAt)) < (row.ok ? KEEP_MS : KEEP_FAILED_MS)) return row.ok ? { preview: row.data as LinkPreview } : { preview: null, ...((row.data as { unsafe?: boolean } | null)?.unsafe ? { unsafe: true } : {}) }
  if (!mayFetch()) return { preview: null }
  let p = inflight.get(key)
  if (!p) {
    p = fetchPreview(u).then((preview): Look => ({ preview }), (e): Look => ({ preview: null, ...(e instanceof Unsafe ? { unsafe: true } : {}) }))
    inflight.set(key, p)
    p.finally(() => inflight.delete(key))
  }
  const got = await p
  const data = { url: key, ok: !!got.preview, data: (got.preview || (got.unsafe ? { unsafe: true } : null)) as never, fetchedAt: new Date().toISOString() }
  try {
    if (row) await payload.update({ collection: 'link-previews', id: row.id, data, overrideAccess: true })
    else await payload.create({ collection: 'link-previews', data, overrideAccess: true })
  } catch { /* another request stored it first */ }
  return got
}

/** previews older than a day go (called by the clean-up timer) */
export async function dropOldPreviews(payload: Payload) {
  await payload.delete({ collection: 'link-previews', where: { fetchedAt: { less_than: new Date(Date.now() - KEEP_MS).toISOString() } }, overrideAccess: true }).catch(() => {})
}

/* a few previews a minute per person (each one makes the server fetch a page) */
const allow = perMinute(20)

/** `link-preview` {url} → { preview: {…} | null, unsafe?: true } */
export async function linkPreview(ctx: Ctx, b: Record<string, unknown>) {
  if (ctx.viewer.kind !== 'member' && ctx.viewer.kind !== 'staff' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const u = cleanUrl(b.url)
  if (!u) return { preview: null }
  const uid = ctx.viewer.uid
  // (one in the cache costs nothing: the phone asks again when the message goes)
  return await previewFor(ctx.payload, u, () => { if (!allow(uid)) throw new ChatError(ctx.t('chat.err.previewTooFast'), 429); return true })
}

/** for `send`: the preview of `want` when that address is in the text (else none) */
export async function previewForSend(ctx: Ctx, text: string, want: unknown): Promise<LinkPreview | undefined> {
  const u = cleanUrl(want)
  if (!u || !holdsLink(text, u.toString())) return undefined
  const uid = ctx.viewer.uid
  if (!uid) return undefined
  // (the composer already had it fetched: the message takes it from the cache, the page isn't loaded again)
  const { preview, unsafe } = await previewFor(ctx.payload, u, () => allow(uid))
  if (unsafe) throw new ChatError(ctx.t('rule.unsafeLink'))
  return preview || undefined
}
