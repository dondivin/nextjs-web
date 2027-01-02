/*
 * Web links in a message. Members may send them in an accepted private chat, and in a group or channel when they are its
 * admin or it lets everyone (`mayLink` in groups.ts → `checkText` with `links: true`); the team everywhere. A link to a known dangerous site is refused
 * everywhere (link-safety.ts). The phone has the same code (apps/mobile/lib/utils/links.dart).
 */
// (not the endings that are words: "oui.ca va", "merci.de rien" aren't links; with https:// or www. every ending is one)
const TLDS = 'com|net|org|io|bet|xyz|me|co|ly|app|link|site|online|info|biz|tv|gg|fr|bi|rw|cd|ke|tz|ug|za|ng|gh|cm|sn|uk|ch|eu|nl|dev|gov|edu|blog|shop|store'
const ANY = new RegExp(String.raw`(https?:\/\/|www\.|t\.me\/|wa\.me\/|\b[a-z0-9-]{2,}\.(${TLDS})\b)`, 'i')
/** a whole link; not the end of an e-mail address */
const WHOLE = new RegExp(String.raw`(?<![@.\w-])(?:https?:\/\/[^\s<>"]+|www\.[^\s<>"]+|(?:[a-z0-9-]+\.)+(?:${TLDS})\b(?:[/?#][^\s<>"]*)?)`, 'gi')
/** a phone number written as a link stays under the rule for phone numbers */
const PHONE_LINK = /^(https?:\/\/)?(www\.)?(wa\.me|api\.whatsapp\.com)\b/i

export const hasLink = (text: string) => ANY.test(text)
/** the links of a text, without the full stop or bracket after them */
export const linksIn = (text: string) => [...text.matchAll(WHOLE)].map((m) => m[0].replace(/[.,;:!?'")\]]+$/, ''))
/** the text with its links taken out: their numbers and letters aren't what the other rules are about */
export const withoutLinks = (text: string) => text.replace(WHOLE, (l) => (PHONE_LINK.test(l) ? l : ' '))

function same(url: string) {
  try {
    const u = new URL(url.includes('://') ? url : 'https://' + url)
    return u.hostname.toLowerCase() + u.pathname.replace(/\/$/, '') + '?' + u.search.replace(/^\?/, '')
  } catch { return url }
}
/** whether `url` is one of the links of the text ("bbc.com" and "https://bbc.com/" are the same) */
export function holdsLink(text: string, url: string) {
  const want = same(url)
  return linksIn(text).some((l) => same(l) === want)
}
