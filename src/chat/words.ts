/*
 * Blocked words: the site-wide list (Chat settings → banned words) and each group's / channel's own list
 * (chat-rooms.bannedWords, set by its owner / admins in the chat or by the team in the back office).
 * Matching ignores case, spaces, punctuation and l33t spelling (1d10t → idiot), so "b a d" and "b4d" are caught too.
 * Words with no latin letters (other alphabets) are matched as written, case ignored.
 *
 * Shared by the chat (src/chat/service.ts) and the back office (actions/groups.ts).
 */
export const WORDS_MAX = 100   // words per room
export const WORD_LEN = 40     // one word

/** The text with l33t spelling undone, lower case, letters only. */
export const norm = (s: string) =>
  s.toLowerCase().replace(/[0@]/g, 'o').replace(/[1!|]/g, 'i').replace(/3/g, 'e').replace(/4/g, 'a').replace(/[5$]/g, 's').replace(/7/g, 't').replace(/[^a-z]/g, '')

/** Does the text contain one of the words? */
export function hitsWord(text: string, words: readonly string[]): boolean {
  if (!words.length || !text) return false
  const n = norm(text), low = text.toLowerCase()
  for (const w of words) {
    const s = String(w).toLowerCase()
    const b = s.replace(/[^a-z]/g, '')
    if (b ? n.includes(b) : s.trim() && low.includes(s.trim())) return true
  }
  return false
}

/** A word list as typed (one per line or separated by commas) or sent as an array: tidied, duplicates removed, capped. */
export function cleanWords(raw: unknown): string[] {
  const parts = Array.isArray(raw) ? raw.map(String) : String(raw ?? '').split(/[\n,]+/)
  const out: string[] = [], seen = new Set<string>()
  for (const p of parts) {
    const w = p.replace(/\s+/g, ' ').trim().slice(0, WORD_LEN)
    const k = w.toLowerCase()
    if (!w || seen.has(k)) continue
    seen.add(k); out.push(w)
    if (out.length >= WORDS_MAX) break
  }
  return out
}

/** A room's own blocked words as stored. */
export const roomWords = (room: { bannedWords?: unknown } | null | undefined): string[] =>
  room && Array.isArray(room.bannedWords) ? room.bannedWords.filter((w): w is string => typeof w === 'string' && !!w.trim()) : []
