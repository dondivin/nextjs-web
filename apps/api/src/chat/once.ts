import { clusterOn, sharedGet, sharedSet } from './cluster'

/** One thing per key in `ms`: `const first = onceIn('invite', 3600e3); await first(key)` → false when it already happened.
 *  `forget(key)`: it didn't work after all. Kept in memory (and shared between processes when there are several). */
export function onceIn(name: string, ms: number) {
  const seen = new Map<string, number>()
  const first = async (key: string) => {
    const now = Date.now(), at = seen.get(key)
    if (at && now - at < ms) return false
    if (seen.size > 5000) for (const [k, t] of seen) if (now - t >= ms) seen.delete(k)
    seen.set(key, now)   // (before anything is waited for: two at once are still one)
    if (!clusterOn()) return true
    const k = `once:${name}:${key}`
    if (await sharedGet(k)) return false
    await sharedSet(k, '1', ms)
    return true
  }
  first.forget = (key: string) => { seen.delete(key); void sharedSet(`once:${name}:${key}`, '', 1) }
  return first
}
