/*
 * Web links in a message. Members may send them only inside an accepted private chat (`checkText` with `links: true`);
 * the team everywhere. The phone has the same code (apps/mobile/lib/utils/links.dart).
 */
const TLDS = 'com|net|org|io|bet|xyz|me|co|ly|app|link|site|online|info|biz|tv|gg'
const ANY = new RegExp(String.raw`(https?:\/\/|www\.|t\.me\/|wa\.me\/|\b[a-z0-9-]{2,}\.(${TLDS})\b)`, 'i')
/** a whole link; not the end of an e-mail address */
const WHOLE = new RegExp(String.raw`(?<![@.\w-])(?:https?:\/\/[^\s<>"]+|www\.[^\s<>"]+|(?:[a-z0-9-]+\.)+(?:${TLDS})\b(?:[/?#][^\s<>"]*)?)`, 'gi')
/** a phone number written as a link stays under the rule for phone numbers */
const PHONE_LINK = /^(https?:\/\/)?(www\.)?(wa\.me|api\.whatsapp\.com)\b/i

export const hasLink = (text: string) => ANY.test(text)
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
  return [...text.matchAll(WHOLE)].some((m) => same(m[0].replace(/[.,;:!?'")\]]+$/, '')) === want)
}
