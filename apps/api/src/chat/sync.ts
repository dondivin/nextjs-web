import type { Payload } from 'payload'
import { activeMatches, imagesFor, isObjectId, profilesFor, toWire } from './data'
import { joinedGroups, lockWire, mediaPolicy } from './media-policy'
import { seesLine } from './line-rules'
import { placesOf } from './room-lines'
import { pmRoom, relationsOf } from './pm'
import { ChatError, groups as groupsAction, meOf, type Ctx } from './service'

/*
 * Local-first sync, server side (docs/chat-rebuilding.md §31.3, step 2 of §31.12).
 *
 *  - One global, gap-free sequence (`sync-counters`, increased atomically: safe with several processes).
 *  - A change log (`sync-changes`): "entity E of kind K changed in stream S at number seq". Written by the database
 *    hooks (src/chat/hooks.ts), so a change made by the app, the website or the back office is logged the same way.
 *    Streams: a stored room id (lounge, a match id, g:<id>, pm:<a>_<b>, dm:<uid>), 'u:<uid>' (things about one
 *    account) and 'board' (the matches on the board).
 *  - `sync` (pull): the changes after a cursor in the streams this viewer may read, as the entities' current state
 *    (not diffs), deduplicated, oldest first, in pages. A cursor older than the log answers `reset: true`.
 *  - Run-once operations (`sync-ops`): an action sent with an `opId` runs once per account; a retry gets the first
 *    result back (see runOnce, used by the chat-api route for every action).
 */

const LOG_DAYS = 14
const OPS_DAYS = 7
const PAGE = 300
/** A number is given a moment before its row is written: pulls skip rows younger than this, so a later-written lower
 *  number is never jumped over. Live events (the stream) bring the newest changes meanwhile. */
const SETTLE_MS = 2000
/** A run-once record still "running" after this is taken as abandoned. */
const STALE_RUN_MS = 60_000
type Body = Record<string, unknown>
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const model = (payload: Payload, slug: string): any => (payload.db as any).collections[slug]

/** The next number of the global sequence (atomic $inc). */
export async function nextSeq(payload: Payload): Promise<number> {
  await syncIndexes(payload)
  const doc = await model(payload, 'sync-counters').findOneAndUpdate({ key: 'changes' }, { $inc: { value: 1 } }, { upsert: true, new: true, lean: true })
  return Number(doc.value)
}

/** The last number given (0 when nothing changed yet). */
export async function currentSeq(payload: Payload): Promise<number> {
  const doc = await model(payload, 'sync-counters').findOne({ key: 'changes' }).lean()
  return Number(doc?.value) || 0
}

/** Write one change; its number. Never throws (a failed log must not fail the write it describes). */
export async function logChange(payload: Payload, stream: string, kind: string, entity = ''): Promise<number | null> {
  try {
    const at = new Date()   // (before the number: a pull only reads rows older than SETTLE_MS, see sync)
    const seq = await nextSeq(payload)
    await model(payload, 'sync-changes').create({ seq, stream, kind, entity, at })
    return seq
  } catch (e) {
    payload.logger.error({ err: e, msg: '[sync] change not logged' })
    return null
  }
}

/**
 * The indexes the sync relies on, made here rather than left to Mongoose (which builds them in the background, so the
 * first requests could slip past a unique key). Run at start; nextSeq and runOnce wait for it. Safe to run every time.
 */
let indexes: Promise<void> | null = null
export function syncIndexes(payload: Payload): Promise<void> {
  return (indexes ??= (async () => {
    const make = async (slug: string, spec: Record<string, 1>, opts: Record<string, unknown>) => {
      try {
        await model(payload, slug).collection.createIndex(spec, opts)
      } catch (e) {
        payload.logger.warn({ err: e, msg: `[sync] index on ${slug} not made (it may exist with other options)` })
      }
    }
    // an older database may hold a plain index on `at` (made by the collection's own setting): it blocks the expiry one
    for (const slug of ['sync-changes', 'sync-ops']) {
      await model(payload, slug).collection.dropIndex('at_1').catch(() => {})
    }
    await make('sync-counters', { key: 1 }, { unique: true })
    await make('sync-changes', { seq: 1 }, { unique: true })
    await make('sync-ops', { key: 1 }, { unique: true })
    await make('sync-changes', { at: 1 }, { expireAfterSeconds: LOG_DAYS * 86400, name: 'at_ttl' })
    await make('sync-changes', { stream: 1, seq: 1 }, { name: 'stream_seq' })
    await make('sync-ops', { at: 1 }, { expireAfterSeconds: OPS_DAYS * 86400, name: 'at_ttl' })
  })())
}

/** The streams this viewer may read: the lounge, the board's match rooms, my groups, my private chats, my help chat,
 *  my own stream. The team also reads every group and help chat (prefixes). */
async function streamsOf(ctx: Ctx): Promise<{ list: string[]; prefixes: string[] }> {
  const { payload, viewer } = ctx
  const uid = viewer.uid
  const matches = (await activeMatches(payload)).map((m) => String(m.id))
  const list = ['lounge', 'board', ...matches]
  const prefixes: string[] = []
  if (!uid) return { list, prefixes }
  list.push('u:' + uid)
  if (viewer.kind === 'staff') {
    prefixes.push('g:', 'dm:')
    return { list, prefixes }
  }
  list.push('dm:' + uid, 's:' + uid, 'k:' + uid)   // (k: my own devices)
  for (const g of await joinedGroups(payload, uid)) list.push('g:' + g)
  // a contact (accepted private chat): our chat, their stories (s:), their encryption identity (k:)
  for (const r of await relationsOf(payload, uid)) if (r.status === 'accepted') list.push(pmRoom(uid, r.uid), 's:' + r.uid, 'k:' + r.uid)
  return { list, prefixes }
}

/**
 * Pull: the changes after `cursor` (the number the last pull or `hello` gave), as current state.
 * Answers { cursor, more, reset?, messages, deleted, me?, pms?, groups?, matches?, profiles }.
 */
export async function sync(ctx: Ctx, b: Body) {
  const { payload } = ctx
  const given = typeof b.cursor === 'number' || (typeof b.cursor === 'string' && b.cursor.trim() !== '') ? Number(b.cursor) : NaN
  const cursor = Number.isFinite(given) ? Math.max(0, Math.floor(given)) : -1   // -1: none given
  const limit = Math.min(PAGE, Math.max(20, Math.floor(Number(b.limit) || PAGE)))
  const now = await currentSeq(payload)
  // no cursor, one this server never gave, or one older than the log: start again from `hello`
  // (0 is a real cursor: `hello` on a server where nothing changed yet)
  const oldest = await model(payload, 'sync-changes').findOne({}, { seq: 1 }).sort({ seq: 1 }).lean()
  if (cursor < 0 || cursor > now || (oldest && cursor < Number(oldest.seq) - 1)) return { reset: true, cursor: now, more: false }

  const { list, prefixes } = await streamsOf(ctx)
  const or: object[] = [{ stream: { $in: list } }, ...prefixes.map((p) => ({ stream: { $regex: '^' + p.replace(/[:]/g, '\\:') } }))]
  const rows: { seq: number; stream: string; kind: string; entity?: string }[] = await model(payload, 'sync-changes')
    .find({ seq: { $gt: cursor }, at: { $lte: new Date(Date.now() - SETTLE_MS) }, $or: or }, { seq: 1, stream: 1, kind: 1, entity: 1 })
    .sort({ seq: 1 })
    .limit(limit + 1)
    .lean()
  const more = rows.length > limit
  const page = rows.slice(0, limit)
  // the cursor moves to the last row returned (never further: see SETTLE_MS)
  const next = page.length ? page[page.length - 1].seq : cursor

  const msgIds = [...new Set(page.filter((r) => r.kind === 'msg' && isObjectId(r.entity)).map((r) => r.entity as string))]
  const kinds = new Set(page.map((r) => r.kind))
  const out: Record<string, unknown> = { cursor: next, more }

  // messages: their current state, as this viewer may see them (media rules); deleted ones as ids
  if (msgIds.length) {
    const found = await payload.find({ collection: 'chat-messages', where: { id: { in: msgIds } }, pagination: false, depth: 0, overrideAccess: true })
    const imgs = await imagesFor(payload, found.docs)
    const policy = await mediaPolicy(payload), places = await placesOf(payload, ctx.viewer.kind === 'member' ? ctx.viewer.uid || null : null), mine = new Set(places.keys())
    const live = found.docs.filter((d) => !d.deleted)
    const messages = live.map((d) => lockWire(toWire(d, imgs), ctx.viewer, policy, mine)).filter((w) => seesLine(w, ctx.viewer, policy, (id) => places.get(id)))
    const gone = new Set(found.docs.filter((d) => d.deleted).map((d) => String(d.id)))
    for (const id of msgIds) if (!found.docs.some((d) => String(d.id) === id)) gone.add(id)   // removed for good
    out.messages = messages
    out.deleted = [...gone].map((id) => ({ id, room: page.find((r) => r.entity === id)?.stream ?? null }))
    out.profiles = await profilesFor(payload, messages.flatMap((m) => [m.by, m.reply?.by, m.sys?.uid]))
  } else {
    out.messages = []
    out.deleted = []
  }
  // the rest: small lists, sent whole when they changed
  if (kinds.has('me') && ctx.member) out.me = meOf(ctx.member)
  if (kinds.has('rel') && ctx.viewer.kind === 'member' && ctx.viewer.uid) out.pms = await relationsOf(payload, ctx.viewer.uid)
  if (kinds.has('groups')) out.groups = (await groupsAction(ctx, {})).groups
  if (kinds.has('board')) out.matches = await activeMatches(payload)
  // signals: fetch with their own call (stories → `stories`, inbox → `inbox`); identities changed → new sessions needed
  if (kinds.has('stories')) out.stories = true
  if (kinds.has('inbox')) out.inbox = true
  if (kinds.has('keys')) out.keyChanged = [...new Set(page.filter((r) => r.kind === 'keys' && r.entity && r.entity !== ctx.viewer.uid).map((r) => r.entity as string))]
  if (kinds.has('devices')) out.devicesChanged = [...new Set(page.filter((r) => r.kind === 'devices' && r.entity).map((r) => r.entity as string))]
  if (kinds.has('calls')) out.calls = true
  return out
}

/**
 * Run an action once per (account, opId). The first call runs it and keeps the answer; a retry (same opId) gets the
 * kept answer without running it again; a retry while the first is still running gets 409. A failed run is
 * forgotten, so it can be tried again. Without an opId, or for signed-out viewers, it just runs.
 */
export async function runOnce<T extends Record<string, unknown>>(ctx: Ctx, action: string, opId: unknown, run: () => Promise<T>, retry = true): Promise<T> {
  const id = typeof opId === 'string' ? opId.trim() : ''
  if (!id || !ctx.viewer.uid) return run()
  if (!/^[A-Za-z0-9_-]{8,64}$/.test(id)) throw new ChatError(ctx.t('chat.err.opId'))
  await syncIndexes(ctx.payload)
  // the driver directly: Mongoose would cast `result` through the schema and drop its fields
  const ops = model(ctx.payload, 'sync-ops').collection, key = ctx.viewer.uid + '|' + id
  try {
    const now = new Date()
    await ops.insertOne({ key, action, status: 'running', at: now, createdAt: now, updatedAt: now })
  } catch (e) {
    if ((e as { code?: number }).code !== 11000) throw e
    const had = await ops.findOne({ key })
    if (had && had.status === 'done' && had.action === action) return { ...(had.result || {}), replayed: true } as unknown as T
    if (had && had.action !== action) throw new ChatError(ctx.t('chat.err.opId'))
    // a run left "running" for a minute died with its server (restart, crash): forget it and run again
    if (had && had.status === 'running' && Date.now() - new Date(had.at).getTime() > STALE_RUN_MS && retry) {
      await ops.deleteOne({ key, status: 'running', at: had.at })
      return runOnce(ctx, action, opId, run, false)
    }
    throw new ChatError(ctx.t('chat.err.opBusy'), 409)
  }
  try {
    const result = await run()
    await ops.updateOne({ key }, { $set: { status: 'done', result: JSON.parse(JSON.stringify(result ?? {})), updatedAt: new Date() } })
    return result
  } catch (e) {
    await ops.deleteOne({ key }).catch(() => {})
    throw e
  }
}
