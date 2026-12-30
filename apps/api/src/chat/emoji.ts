/**
 * Reactions: one emoji. The first ones offered keep the names they always had ('love', 'fire'…), so that the same reaction is
 * counted once whichever version of the app it came from; any other one is kept as itself.
 */
const NAMED: Record<string, string> = { '❤': 'love', '👍': 'like', '😂': 'laugh', '😮': 'wow', '😢': 'sad', '🙏': 'pray', '🔥': 'fire', '👏': 'clap', '⚽': 'goal' }
export const REACTION_KEYS = Object.values(NAMED)

// (by its shape, not by a list of this Node's: a phone may know newer ones) a flag, a keycap, or a picture with its tone, its
// tags (England…) and what is joined to it (a family)
const PART = '\\p{Extended_Pictographic}(?:\\uFE0F|\\p{Emoji_Modifier})?'
const ONE = new RegExp(`^(?:\\p{Regional_Indicator}{2}|[0-9#*]\\uFE0F?\\u20E3|${PART}[\\u{E0020}-\\u{E007F}]*(?:\\u200D${PART})*)$`, 'u')

/** [v] when it is exactly one emoji, else null */
export const oneEmoji = (v: unknown): string | null => (typeof v === 'string' && v.length <= 40 && ONE.test(v) ? v : null)

/** What a reaction is kept under: a name, or the emoji itself; null: not a reaction */
export function reactionKey(v: unknown): string | null {
  if (typeof v === 'string' && REACTION_KEYS.includes(v)) return v
  const e = oneEmoji(v)
  return e && (NAMED[e.replace(/\uFE0F/g, '')] ?? e)
}
