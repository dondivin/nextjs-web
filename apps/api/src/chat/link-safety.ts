import type { Payload } from 'payload'
import { linksIn } from './links'

/*
 * Links to known dangerous sites (fake sign-in pages, scams) are refused, from everyone, wherever the server can read the
 * text (`checkText`), and when a phone asks for the preview of an address (`link-preview` answers `unsafe`), which is how
 * an end-to-end encrypted message is checked before it is sealed: the server never reads the message itself.
 *
 * The list: Phishing.Database (github.com/Phishing-Database, MIT licence), about 400,000 sites, renewed every day. The whole
 * list comes here and is compared here: no address anyone sends goes to somebody else. Each process keeps it in memory as
 * numbers (8 bytes a site). Without it (not downloaded yet, LINK_SAFETY=off) every link passes.
 */
const LIST = 'https://phish.co.za/latest/phishing-domains-ACTIVE.txt'
const EVERY_MS = 12 * 3600e3
const RETRY_MS = 30 * 60e3
const MIN_SITES = 10_000            // (a shorter answer isn't the list)
const MAX_BYTES = 80 * 1024 * 1024

/** Hosts where anybody can put a page, and the big sites: the list names some of them for one bad page, which would refuse
 *  every link to them. Pages with a host of their own (bad-page.weebly.com) are still refused. */
const SHARED = new Set(`
google.com docs.google.com drive.google.com sites.google.com forms.gle goo.gl maps.google.com maps.app.goo.gl meet.google.com play.google.com translate.google.com storage.googleapis.com firebasestorage.googleapis.com googleapis.com googleusercontent.com page.link app.link onelink.me
youtube.com youtu.be m.youtube.com facebook.com m.facebook.com l.facebook.com fb.me fb.com fb.watch instagram.com l.instagram.com threads.net threads.com whatsapp.com chat.whatsapp.com wa.me t.me telegram.me telegram.org telegra.ph x.com twitter.com t.co tiktok.com vm.tiktok.com linkedin.com lnkd.in pinterest.com pin.it reddit.com redd.it snapchat.com discord.com discord.gg twitch.tv
apple.com apps.apple.com icloud.com microsoft.com live.com onedrive.live.com 1drv.ms sharepoint.com office.com forms.office.com sway.office.com outlook.com amazon.com amzn.to a.co amazonaws.com s3.amazonaws.com cloudfront.net azurewebsites.net windows.net r2.dev digitaloceanspaces.com backblazeb2.com
github.com github.io githubusercontent.com raw.githubusercontent.com gitlab.com gitlab.io netlify.app vercel.app pages.dev workers.dev web.app firebaseapp.com herokuapp.com onrender.com replit.app glitch.me blogspot.com wordpress.com medium.com weebly.com wix.com wixsite.com webflow.io squarespace.com shopify.com myshopify.com notion.so notion.site canva.com canva.site figma.com framer.app framer.website gamma.app gamma.site substack.com
dropbox.com wetransfer.com we.tl mediafire.com mega.nz scribd.com issuu.com slideshare.net archive.org imgur.com vimeo.com soundcloud.com spotify.com open.spotify.com netflix.com wikipedia.org bbc.com bbc.co.uk cnn.com
bit.ly tinyurl.com is.gd v.gd cutt.ly rebrand.ly ow.ly buff.ly rb.gy shorturl.at s.id tiny.cc linktr.ee typeform.com surveymonkey.com jotform.com form.jotform.com mailchi.mp eventbrite.com gofundme.com change.org zoom.us paypal.com paypal.me ebay.com alibaba.com aliexpress.com booking.com airbnb.com translate.goog
`.split(/\s+/).filter(Boolean))

type State = { sites: Float64Array; tag: string; at: number; timer?: ReturnType<typeof setTimeout> }
const G = globalThis as unknown as { __ocLinkSafety?: State }
const S = (G.__ocLinkSafety ||= { sites: new Float64Array(0), tag: '', at: 0 })

/** a site's name as a number (53 bits: among 400,000 sites two different names never meet in practice) */
function num(s: string) {
  let a = 0xdeadbeef, b = 0x41c6ce57
  for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); a = Math.imul(a ^ c, 2654435761); b = Math.imul(b ^ c, 1597334677) }
  a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909)
  b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909)
  return 4294967296 * (2097151 & b) + (a >>> 0)
}
function holds(n: number) {
  let lo = 0, hi = S.sites.length - 1
  while (lo <= hi) { const mid = (lo + hi) >> 1, v = S.sites[mid]; if (v === n) return true; if (v < n) lo = mid + 1; else hi = mid - 1 }
  return false
}
const bare = (host: string) => host.toLowerCase().replace(/\.$/, '').replace(/^www\./, '')

/** Is this site on the list, by its own name or by the site it belongs to (login.bad.com → bad.com)? */
export function unsafeHost(host: string): boolean {
  if (!S.sites.length) return false
  const parts = bare(host).split('.')
  // (never by an ending alone: "com")
  for (let i = 0; i <= parts.length - 2; i++) { const name = parts.slice(i).join('.'); if (!SHARED.has(name) && holds(num(name))) return true }
  return false
}
/** Is one of the text's links to such a site? */
export function unsafeIn(text: string): boolean {
  if (!S.sites.length) return false
  return linksIn(text).some((l) => { try { return unsafeHost(new URL(l.includes('://') ? l : 'https://' + l).hostname) } catch { return false } })
}

/** Use these sites from now on (the list, or a test's). */
export function setUnsafeSites(names: Iterable<string>) {
  const all: number[] = []
  for (const n of names) { const s = bare(n.trim()); if (s && !s.startsWith('#') && s.includes('.')) all.push(num(s)) }
  S.sites = Float64Array.from(all).sort()
  return S.sites.length
}

/** Download the list, when it changed. False: it didn't work, the one we have stays. */
async function renew(payload: Payload): Promise<boolean> {
  try {
    const r = await fetch(LIST, { headers: S.tag ? { 'if-none-match': S.tag } : {}, signal: AbortSignal.timeout(180_000) })
    if (r.status === 304) { S.at = Date.now(); return true }
    if (!r.ok || !r.body) throw new Error('answered ' + r.status)
    // (line by line as it comes: the chat isn't held up by a list of 11 MB)
    const names: string[] = [], text = new TextDecoder()
    let left = '', size = 0
    for await (const part of r.body as unknown as AsyncIterable<Uint8Array>) {
      size += part.length
      if (size > MAX_BYTES) throw new Error('too big')
      const lines = (left + text.decode(part, { stream: true })).split('\n')
      left = lines.pop() || ''
      for (const l of lines) names.push(l)
    }
    if (left) names.push(left)
    if (names.length < MIN_SITES) throw new Error(`only ${names.length} lines`)
    const n = setUnsafeSites(names)
    S.tag = r.headers.get('etag') || ''
    S.at = Date.now()
    payload.logger.info(`[links] ${n} dangerous sites known`)
    return true
  } catch (e) {
    payload.logger.warn(`[links] the list of dangerous sites did not come (${(e as Error).message}): ${S.sites.length ? 'the last one stays' : 'links are not checked'}; again in 30 minutes`)
    return false
  }
}

/** Start once per server process (payload onInit). */
export function startLinkSafety(payload: Payload) {
  if (S.timer || /^(off|false|0|no)$/i.test(process.env.LINK_SAFETY || '') || process.env.NODE_ENV === 'test' || process.env.NEXT_PHASE === 'phase-production-build') return
  const next = (ms: number) => { S.timer = setTimeout(async () => next((await renew(payload)) ? EVERY_MS : RETRY_MS), ms); S.timer.unref?.() }   // (doesn't keep scripts alive)
  next(3000)
}
