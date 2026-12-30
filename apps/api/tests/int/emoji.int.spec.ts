// Reactions: every emoji the app offers is taken, one only, and those with a name are kept under it.
import { readFileSync } from 'fs'
import { describe, expect, it } from 'vitest'
import { oneEmoji, reactionKey } from '@/chat/emoji'

const groups = JSON.parse(readFileSync('../mobile/assets/emojis.json', 'utf8')) as { e: [string, string, string, number][] }[]
const all = groups.flatMap((g) => g.e)

describe('reactions', () => {
  it('takes every emoji of the app, in every skin tone', () => {
    expect(all.length).toBeGreaterThan(1800)
    for (const [e, , , flags] of all) {
      expect(oneEmoji(e), e).toBe(e)
      if (!(flags & 1)) continue
      const r = [...e], rest = r.slice(r[1] === '\uFE0F' ? 2 : 1).join('')
      for (const tone of ['🏻', '🏼', '🏽', '🏾', '🏿']) expect(oneEmoji(r[0] + tone + rest), e + tone).toBe(r[0] + tone + rest)
    }
  })
  it('counts the same one once, under its name', () => {
    expect(['❤️', '❤', 'love', '👍', '⚽', '👍🏽', '🥳'].map(reactionKey)).toEqual(['love', 'love', 'love', 'like', 'goal', '👍🏽', '🥳'])
  })
  it('refuses all the rest', () => {
    for (const x of ['', 'a', '1', '😀😀', '$set', 'a.b', '__proto__', 'constructor', '😀 ', '<b>', '👨‍👩‍👧'.repeat(9), null, 5, {}]) expect(reactionKey(x), String(x)).toBeNull()
  })
})
