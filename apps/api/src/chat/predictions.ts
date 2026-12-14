import type { Payload } from 'payload'
import { isObjectId } from './data'
import { ChatError, type Ctx } from './service'

/*
 * I2 Match predictions: who wins (home · draw · away), open until kick-off, +10 points when right. Settled when anyone
 * reads them after the match is over (no background job): `settle` below.
 */
export const PREDICTION_POINTS = 10
type Pick = 'home' | 'draw' | 'away'
const PICKS: Pick[] = ['home', 'draw', 'away']
type Body = Record<string, unknown>
const idOf = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

type MatchDoc = { id: string | number; status?: string | null; startsAt?: string | null; scoreHome?: number | null; scoreAway?: number | null; home?: string; away?: string }
const winnerOf = (m: MatchDoc): Pick | null => {
  if (m.status !== 'ft' || m.scoreHome == null || m.scoreAway == null) return null
  return m.scoreHome > m.scoreAway ? 'home' : m.scoreHome < m.scoreAway ? 'away' : 'draw'
}
const isOpen = (m: MatchDoc) => m.status === 'upcoming' && (!m.startsAt || Date.parse(m.startsAt) > Date.now())

/** Mark the waiting predictions of these finished matches right or wrong. */
async function settle(payload: Payload, matchIds: string[]) {
  if (!matchIds.length) return
  const done = await payload.find({ collection: 'matches', where: { and: [{ id: { in: matchIds } }, { status: { equals: 'ft' } }] }, pagination: false, depth: 0, overrideAccess: true, select: { status: true, scoreHome: true, scoreAway: true } })
  for (const m of done.docs as MatchDoc[]) {
    const win = winnerOf(m)
    if (!win) continue
    const waiting = await payload.find({ collection: 'predictions', where: { and: [{ match: { equals: m.id } }, { result: { equals: 'waiting' } }] }, pagination: false, depth: 0, overrideAccess: true })
    for (const p of waiting.docs) {
      const right = p.pick === win
      await payload.update({ collection: 'predictions', id: p.id, data: { result: right ? 'right' : 'wrong', points: right ? PREDICTION_POINTS : 0 }, overrideAccess: true })
    }
  }
}

async function shares(payload: Payload, matchId: string) {
  const n = await Promise.all(PICKS.map((pick) => payload.count({ collection: 'predictions', where: { and: [{ match: { equals: matchId } }, { pick: { equals: pick } }] }, overrideAccess: true })))
  return { home: n[0].totalDocs, draw: n[1].totalDocs, away: n[2].totalDocs, total: n[0].totalDocs + n[1].totalDocs + n[2].totalDocs }
}

async function loadMatch(ctx: Ctx, id: unknown) {
  if (!isObjectId(id)) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
  const m = (await ctx.payload.findByID({ collection: 'matches', id, depth: 0, overrideAccess: true, disableErrors: true, select: { status: true, startsAt: true, scoreHome: true, scoreAway: true, home: true, away: true } })) as MatchDoc | null
  if (!m) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
  return m
}

/** One match as I see it: the shares, my pick and how it went. */
async function matchView(ctx: Ctx, m: MatchDoc) {
  const id = String(m.id)
  if (m.status === 'ft') await settle(ctx.payload, [id])
  const mine = ctx.member ? (await ctx.payload.find({ collection: 'predictions', where: { key: { equals: `${id}|${ctx.member.id}` } }, limit: 1, depth: 0, overrideAccess: true })).docs[0] : undefined
  return { id, open: isOpen(m), ...(await shares(ctx.payload, id)), mine: (mine?.pick as Pick | undefined) ?? null, result: mine?.result ?? null, winner: winnerOf(m) }
}

/** Vote (or change my vote) until kick-off. */
export async function predict(ctx: Ctx, b: Body) {
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const m = await loadMatch(ctx, b.match)
  const pick = PICKS.find((p) => p === b.pick)
  if (!pick) throw new ChatError(ctx.t('chat.err.notAllowed'))
  if (!isOpen(m)) throw new ChatError(ctx.t('pred.err.closed'), 409)
  const key = `${m.id}|${ctx.member.id}`
  const had = (await ctx.payload.find({ collection: 'predictions', where: { key: { equals: key } }, limit: 1, depth: 0, overrideAccess: true })).docs[0]
  if (had) await ctx.payload.update({ collection: 'predictions', id: had.id, data: { pick }, overrideAccess: true })
  else await ctx.payload.create({ collection: 'predictions', data: { key, match: String(m.id), member: ctx.member.id, pick, result: 'waiting', points: 0 }, overrideAccess: true })
  return { match: await matchView(ctx, m) }
}

/** `match`: that match's poll. `me: true`: my record (points, streak, the last 20). */
export async function predictions(ctx: Ctx, b: Body) {
  const out: Record<string, unknown> = {}
  if (b.match !== undefined) out.match = await matchView(ctx, await loadMatch(ctx, b.match))
  if (b.me === true) {
    if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
    const where = { member: { equals: ctx.member.id } }
    const waiting = await ctx.payload.find({ collection: 'predictions', where: { and: [where, { result: { equals: 'waiting' } }] }, pagination: false, depth: 0, overrideAccess: true, select: { match: true } })
    await settle(ctx.payload, [...new Set(waiting.docs.map((p) => idOf(p.match)))])
    const all = await ctx.payload.find({ collection: 'predictions', where, sort: '-createdAt', limit: 500, depth: 0, overrideAccess: true })
    const settled = all.docs.filter((p) => p.result === 'right' || p.result === 'wrong')
    let streak = 0
    for (const p of settled) { if (p.result !== 'right') break; streak++ }
    let best = 0, run = 0
    for (const p of [...settled].reverse()) { run = p.result === 'right' ? run + 1 : 0; best = Math.max(best, run) }
    const recent = all.docs.slice(0, 20)
    const ms = recent.length ? await ctx.payload.find({ collection: 'matches', where: { id: { in: recent.map((p) => idOf(p.match)) } }, pagination: false, depth: 0, overrideAccess: true, select: { home: true, away: true, startsAt: true } }) : { docs: [] }
    const byId = new Map((ms.docs as MatchDoc[]).map((m) => [String(m.id), m]))
    out.me = {
      points: all.docs.reduce((n, p) => n + (p.points ?? 0), 0),
      right: settled.filter((p) => p.result === 'right').length,
      settled: settled.length,
      streak, best,
      recent: recent.flatMap((p) => {
        const m = byId.get(idOf(p.match))
        return m ? [{ match: String(m.id), home: m.home ?? '', away: m.away ?? '', startsAt: m.startsAt ?? null, pick: p.pick, result: p.result ?? 'waiting', points: p.points ?? 0 }] : []
      }),
    }
  }
  return out
}
