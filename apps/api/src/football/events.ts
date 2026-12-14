import type { Payload } from 'payload'
import type { ApiEvent, ApiFixture } from './api'
import type { MatchEvent } from '../chat/data'

/*
 * Goals and cards → the match's chat room, live. Each event is a chat message with no author and no text, only an
 * `event` (shown as a line in the conversation and in the chat list, translated in the browser). Saving it as a message
 * gives the rest for free: live delivery (the messages hook), history, the room moving up in the list.
 *
 * API-Football gives no event ids and sometimes corrects an event (scorer named later, minute moved) or takes a goal
 * back (VAR). So each pass compares the API's list with what the room already has:
 *   same event (kind, team, player, minute)        → nothing
 *   same kind + team within 5 minutes              → the message is corrected in place
 *   new                                            → posted (oldest first)
 *   gone for 2 passes in a row (not a blip)        → a goal is marked taken back; a card is removed
 * Penalty shoot-out kicks and missed penalties are not posted.
 */

const GOALS = new Set(['goal', 'own', 'pen'])
const group = (k: MatchEvent['k']) => (GOALS.has(k) ? 'goal' : 'card')

function kindOf(e: ApiEvent): MatchEvent['k'] | null {
  const d = (e.detail || '').toLowerCase()
  if (/shoot/i.test(e.comments || '')) return null   // penalty shoot-out
  if (e.type === 'Goal') return d.includes('own') ? 'own' : d.includes('missed') ? null : d.includes('penalty') ? 'pen' : 'goal'
  if (e.type === 'Card') return d.includes('second') ? 'red2' : d.includes('red') ? 'red' : d.includes('yellow') ? 'yellow' : null
  return null
}

/** The API's goals and cards of one fixture, oldest first. */
export function eventsOf(f: ApiFixture): MatchEvent[] {
  const out: MatchEvent[] = []
  for (const e of f.events || []) {
    const k = kindOf(e)
    if (!k || e.time?.elapsed == null || !e.team?.id) continue
    const side = e.team.id === f.teams.home.id ? 'home' : 'away'
    const min = Number(e.time.elapsed), x = e.time.extra ? Number(e.time.extra) : null
    const who = e.player?.id ? String(e.player.id) : (e.player?.name || '').trim().toLowerCase() || '?'
    out.push({
      k, min, x, side, team: String(e.team.name || (side === 'home' ? f.teams.home.name : f.teams.away.name)).slice(0, 60),
      player: e.player?.name ? e.player.name.slice(0, 60) : null,
      assist: k === 'goal' && e.assist?.name ? e.assist.name.slice(0, 60) : null,
      key: [k, e.team.id, who, min, x ?? 0].join('|'),
    })
  }
  return out.sort((a, b) => a.min - b.min || (a.x ?? 0) - (b.x ?? 0))
}

// messages missing from the API's list once already (removed only when missing twice in a row)
const g = globalThis as unknown as { __ocEvMissing?: Set<string> }
const MISSING = g.__ocEvMissing || (g.__ocEvMissing = new Set())

type Stored = { id: string; ev: MatchEvent; deleted: boolean }
const sameShown = (a: MatchEvent, b: MatchEvent) => a.k === b.k && a.min === b.min && (a.x ?? null) === (b.x ?? null) && a.player === b.player && a.assist === b.assist && a.team === b.team && !a.off

/** Brings each fixture's room in line with its events. Fixtures without an `events` list are skipped. Returns messages changed. */
export async function syncMatchEvents(payload: Payload, fixtures: ApiFixture[]): Promise<number> {
  const withEvents = fixtures.filter((f) => Array.isArray(f.events))
  if (!withEvents.length) return 0
  const found = await payload.find({ collection: 'matches', where: { apiId: { in: withEvents.map((f) => f.fixture.id) } }, pagination: false, depth: 0, overrideAccess: true, select: { apiId: true } })
  const roomOf = new Map(found.docs.map((d) => [Number(d.apiId), String(d.id)]))
  let changed = 0
  for (const f of withEvents) {
    const room = roomOf.get(f.fixture.id)
    if (!room) continue
    const want = eventsOf(f)
    const res = await payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: room } }, { event: { exists: true } }] }, pagination: false, depth: 0, overrideAccess: true, select: { event: true, deleted: true } })
    const have: Stored[] = res.docs.filter((d) => d.event && typeof d.event === 'object').map((d) => ({ id: String(d.id), ev: d.event as unknown as MatchEvent, deleted: !!d.deleted }))
    const live = have.filter((h) => !h.deleted)

    // 1. exact matches
    const left = new Set(live), todo: MatchEvent[] = []
    for (const w of want) {
      const h = [...left].find((x) => x.ev.key === w.key)
      if (!h) { todo.push(w); continue }
      left.delete(h); MISSING.delete(h.id)
      if (h.ev.off) { await update(payload, h.id, { ...h.ev, off: false }); changed++ }   // given again
    }
    // 2. corrections: same kind of event, same team, close minute
    const fresh: MatchEvent[] = []
    for (const w of todo) {
      const h = [...left].find((x) => group(x.ev.k) === group(w.k) && x.ev.side === w.side && Math.abs(x.ev.min - w.min) <= 5)
      if (!h) { fresh.push(w); continue }
      left.delete(h); MISSING.delete(h.id)
      const next = { ...w, score: h.ev.score ?? null }
      if (!sameShown(h.ev, next) || h.ev.key !== w.key) { await update(payload, h.id, next); changed++ }
    }
    // 3. new ones. The score after a goal is only known for sure when it is the only new goal of this pass.
    const newGoals = fresh.filter((w) => GOALS.has(w.k))
    const knownGoals = have.filter((h) => !h.deleted && !h.ev.off && GOALS.has(h.ev.k)).length
    const total = (f.goals.home ?? 0) + (f.goals.away ?? 0)
    for (const w of fresh) {
      const score: [number, number] | null = newGoals.length === 1 && w === newGoals[0] && knownGoals + 1 === total ? [f.goals.home ?? 0, f.goals.away ?? 0] : null
      await payload.create({ collection: 'chat-messages', data: { room, event: { ...w, score } as never, isMod: false }, overrideAccess: true })
      changed++
    }
    // 4. gone from the API: a goal is taken back, a card removed (after a second pass confirms it)
    for (const h of left) {
      if (h.ev.off) continue
      if (!MISSING.has(h.id)) { MISSING.add(h.id); continue }
      MISSING.delete(h.id)
      if (GOALS.has(h.ev.k)) await update(payload, h.id, { ...h.ev, off: true })
      else await payload.update({ collection: 'chat-messages', id: h.id, data: { deleted: true, deletedBy: 'API-Football', deletedAt: new Date().toISOString() }, overrideAccess: true })
      changed++
    }
  }
  return changed
}

function update(payload: Payload, id: string, ev: MatchEvent) {
  return payload.update({ collection: 'chat-messages', id, data: { event: ev as never }, overrideAccess: true })
}
