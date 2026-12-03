import type { Payload } from 'payload'
import type { ApiFixture } from './api'

/*
 * A match's full details from API-Football, kept on the match (`details`, json) for the Results page and the back office:
 * round, stadium, referee, half-time / extra-time / penalty scores, team statistics, line-ups (with each player's rating,
 * goals, cards) and the timeline. They only come in answers by id (/fixtures?ids=…), which the sync already makes for
 * live matches (goals and cards) and for every match that just finished (its final state): saving them costs no call.
 * Matches that never got them (older days, server off at the time…) are fetched when someone opens them (ondemand.ts).
 * Kept compact (short keys, ~6–10 KB a match) and never sent with the board's live updates.
 */

export type DetailPlayer = { n: string; num?: number | null; pos?: string | null; r?: number | null; g?: number; as?: number; y?: number; rc?: number; c?: boolean; min?: number | null }
export type DetailLineup = { side: 'home' | 'away'; formation?: string | null; coach?: string | null; xi: DetailPlayer[]; subs: DetailPlayer[] }
export type DetailEvent = { t: 'goal' | 'own' | 'pen' | 'miss' | 'yellow' | 'red' | 'red2' | 'sub' | 'var'; min: number; x?: number | null; side: 'home' | 'away'; player?: string | null; other?: string | null; detail?: string | null }
export type MatchDetails = {
  v: 1
  round?: string | null; venue?: string | null; city?: string | null; referee?: string | null
  ht?: [number, number] | null; et?: [number, number] | null; pen?: [number, number] | null
  stats?: { k: string; h: number | string | null; a: number | string | null }[]
  lineups?: DetailLineup[]
  events?: DetailEvent[]
}

/* API statistic names → our keys (the browser translates `st.<key>`), in the order they are shown */
const STATS: [string, string][] = [
  ['Ball Possession', 'possession'], ['expected_goals', 'xg'], ['Total Shots', 'shots'], ['Shots on Goal', 'shotsOn'],
  ['Shots off Goal', 'shotsOff'], ['Blocked Shots', 'blocked'], ['Shots insidebox', 'inside'], ['Shots outsidebox', 'outside'],
  ['Corner Kicks', 'corners'], ['Offsides', 'offsides'], ['Fouls', 'fouls'], ['Yellow Cards', 'yellow'], ['Red Cards', 'red'],
  ['Goalkeeper Saves', 'saves'], ['Total passes', 'passes'], ['Passes accurate', 'passesOk'], ['Passes %', 'passesPct'], ['Free Kicks', 'freeKicks'],
]
const pair = (s?: { home: number | null; away: number | null } | null): [number, number] | null =>
  s && s.home != null && s.away != null ? [Number(s.home), Number(s.away)] : null
const txt = (v: unknown, max = 80) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, max) : null)
const num = (v: unknown) => (v == null || v === '' || Number.isNaN(Number(v)) ? null : Number(v))

/** The details carried by an answer by id. Null when the answer has none (answers by date / live list). */
export function detailsOf(f: ApiFixture): MatchDetails | null {
  if (!Array.isArray(f.statistics) && !Array.isArray(f.lineups) && !Array.isArray(f.events)) return null
  const sideOf = (teamId?: number | null) => (teamId === f.teams.home.id ? 'home' : 'away') as 'home' | 'away'
  const d: MatchDetails = { v: 1, round: txt(f.league.round), venue: txt(f.fixture.venue?.name), city: txt(f.fixture.venue?.city), referee: txt(f.fixture.referee?.replace(/,.*$/, '')) }
  d.ht = pair(f.score?.halftime); d.et = pair(f.score?.extratime); d.pen = pair(f.score?.penalty)

  // statistics: one list per team → [key, home, away]
  const st = f.statistics || []
  const h = st.find((s) => s.team?.id === f.teams.home.id), a = st.find((s) => s.team?.id === f.teams.away.id)
  if (h || a) {
    const val = (list: typeof h, type: string) => { const v = list?.statistics?.find((x) => x.type === type)?.value; return v == null ? null : typeof v === 'number' ? v : String(v).slice(0, 12) }
    d.stats = STATS.map(([type, k]) => ({ k, h: val(h, type), a: val(a, type) })).filter((s) => s.h != null || s.a != null)
  }

  // players' numbers from the match (rating, goals, cards, minutes) to put on the line-ups
  const perf = new Map<number, Partial<DetailPlayer>>()
  for (const t of f.players || []) for (const p of t.players || []) {
    const s = p.statistics?.[0]
    if (!p.player?.id || !s) continue
    perf.set(p.player.id, {
      r: Number(s.games?.rating) > 0 ? Math.round(Number(s.games?.rating) * 10) / 10 : null,   // (no rating: didn't play)
      g: Number(s.goals?.total) || undefined, as: Number(s.goals?.assists) || undefined,
      y: Number(s.cards?.yellow) || undefined, rc: Number(s.cards?.red) || undefined, c: s.games?.captain || undefined, min: num(s.games?.minutes),
    })
  }
  if (Array.isArray(f.lineups) && f.lineups.length) {
    const player = (x: { player: { id: number | null; name: string; number: number | null; pos: string | null } }): DetailPlayer => ({
      n: String(x.player?.name || '?').slice(0, 60), num: num(x.player?.number), pos: txt(x.player?.pos, 3), ...(x.player?.id ? perf.get(x.player.id) : {}),
    })
    d.lineups = f.lineups.map((l) => ({ side: sideOf(l.team?.id), formation: txt(l.formation, 12), coach: txt(l.coach?.name, 60), xi: (l.startXI || []).map(player), subs: (l.substitutes || []).map(player) }))
  }

  if (Array.isArray(f.events)) {
    d.events = []
    for (const e of f.events) {
      if (e.time?.elapsed == null) continue
      const dt = (e.detail || '').toLowerCase()
      const t: DetailEvent['t'] | null =
        e.type === 'Goal' ? (dt.includes('own') ? 'own' : dt.includes('missed') ? 'miss' : dt.includes('penalty') ? 'pen' : 'goal')
        : e.type === 'Card' ? (dt.includes('second') ? 'red2' : dt.includes('red') ? 'red' : 'yellow')
        : e.type === 'subst' ? 'sub' : e.type === 'Var' ? 'var' : null
      if (!t) continue
      d.events.push({ t, min: Number(e.time.elapsed), x: e.time.extra ? Number(e.time.extra) : null, side: sideOf(e.team?.id), player: txt(e.player?.name, 60), other: txt(e.assist?.name, 60), detail: t === 'var' ? txt(e.detail, 60) : /shoot/i.test(e.comments || '') ? 'shootout' : null })
    }
  }
  return d
}

/** Saves the details carried by these answers on their matches (only what changed). Returns how many matches changed. */
export async function saveDetails(payload: Payload, fixtures: ApiFixture[]): Promise<number> {
  const withDetails = fixtures.map((f) => [f, detailsOf(f)] as const).filter((x): x is readonly [ApiFixture, MatchDetails] => !!x[1])
  if (!withDetails.length) return 0
  const found = await payload.find({ collection: 'matches', where: { apiId: { in: withDetails.map(([f]) => f.fixture.id) } }, pagination: false, depth: 0, overrideAccess: true, select: { apiId: true, details: true } })
  const byApi = new Map(found.docs.map((d) => [Number(d.apiId), d]))
  let n = 0
  for (const [f, details] of withDetails) {
    const doc = byApi.get(f.fixture.id)
    if (!doc || JSON.stringify(doc.details) === JSON.stringify(details)) continue
    await payload.update({ collection: 'matches', id: String(doc.id), data: { details: details as never, detailsAt: new Date().toISOString() }, overrideAccess: true, context: { footballSync: true } })
    n++
  }
  return n
}
