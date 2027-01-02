/** At most `n` a minute per person, in this process: `const allow = perMinute(20); allow(uid)` → false when it is too many. */
export const perMinute = (n: number) => atMost(n, 60e3)
/** The same over any time. */
export function atMost(n: number, ms: number) {
  const recent = new Map<string, number[]>()
  return (uid: string) => {
    const now = Date.now(), list = (recent.get(uid) || []).filter((t) => now - t < ms)
    if (list.length >= n) return false
    list.push(now); recent.set(uid, list)
    if (recent.size > 5000) for (const [k, v] of recent) if (!v.length || now - v[v.length - 1] > ms) recent.delete(k)
    return true
  }
}
