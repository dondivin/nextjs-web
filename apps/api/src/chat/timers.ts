import type { Payload } from 'payload'
import { dropTranslations } from './translate'
import type { ChatMessage } from '../payload-types'
import { holdLock } from './cluster'
import { isObjectId } from './data'
import { groupIdOf, groupRoom, memberUids, roomAccess } from './groups'
import { findPair, pmMembers, pmRoom } from './pm'
import { ChatError, type Ctx } from './service'

/*
 * Messages that go by themselves.
 *
 *  - Disappearing messages: a private chat (its `chat-requests` document) or a group (`chat-rooms`) has a time, `timer`
 *    in seconds. A message that arrives meanwhile gets `expiresAt` (createMessage); older ones stay. Either person of a
 *    private chat sets it, in a group its admins. Setting it leaves a line in the chat (`note`), without a notification.
 *  - View-once photos (`once`): sealed photos only (src/chat/e2ee.ts). Each person opens it once (`once-open`); when
 *    everyone has, or after ONCE_DAYS, the encrypted file and the sealed message holding its key are erased.
 *
 * Erased means erased: the words, files, reactions and earlier versions leave the database and the storage. What stays
 * for KEEP_DAYS is an empty `deleted` message, so that phones which were away drop their copy (sync); then it goes too.
 * Reports keep their own copy of the text, as they always did.
 */
export const TIMERS = [0, 86400, 7 * 86400, 90 * 86400]
export const ONCE_DAYS = 14
const KEEP_DAYS = 15   // (longer than the change log: src/chat/sync.ts LOG_DAYS)
const EVERY_MS = 60e3

type Body = Record<string, unknown>
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')
const later = (ms: number) => new Date(Date.now() + ms).toISOString()

/** The time of the chat stored as `room`, in seconds (0: messages stay). */
export async function timerOf(payload: Payload, room: string): Promise<number> {
  const pair = pmMembers(room), gid = groupIdOf(room)
  if (pair) return Number((await findPair(payload, pair[0], pair[1]))?.timer) || 0
  if (gid) return Number((await payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, select: { timer: true } }))?.timer) || 0
  return 0
}

/** `chat-timer` {room: pm:<uid> | g:<id>, seconds} → the time as it is now. */
export async function chatTimer(ctx: Ctx, b: Body) {
  const refuse = () => new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const me = ctx.viewer.uid, app = typeof b.room === 'string' ? b.room : '', timer = Number(b.seconds)
  if (!me || !TIMERS.includes(timer)) throw refuse()
  const gid = groupIdOf(app), other = app.startsWith('pm:') ? app.slice(3) : ''
  let stored: string
  if (gid) {
    const acc = await roomAccess(ctx.payload, ctx.viewer, gid)
    if (!acc?.isAdmin || acc.room.kind === 'channel') throw refuse()
    if ((Number(acc.room.timer) || 0) === timer) return { timer }
    await ctx.payload.update({ collection: 'chat-rooms', id: gid, overrideAccess: true, data: { timer } })
    stored = groupRoom(gid)
  } else {
    const pair = ctx.viewer.kind === 'member' && isObjectId(other) ? await findPair(ctx.payload, me, other) : null
    if (pair?.status !== 'accepted') throw refuse()
    if ((Number(pair.timer) || 0) === timer) return { timer }
    await ctx.payload.update({ collection: 'chat-requests', id: pair.id, overrideAccess: true, data: { timer } })
    stored = pmRoom(me, other)
  }
  // the line in the chat: the app words it from `note`; `text` is for what doesn't know it (the website, older apps)
  const when = ctx.t(timer === 0 ? 'timer.off' : timer === 86400 ? 'timer.day' : timer === 7 * 86400 ? 'timer.week' : 'timer.quarter')
  await ctx.payload.create({
    collection: 'chat-messages', overrideAccess: true,
    data: { room: stored, ...(ctx.viewer.kind === 'staff' ? { staffAuthor: me, isMod: true } : { author: me }), text: ctx.t('timer.note', { when }), note: { k: 'timer', s: timer } },
  })
  return { timer }
}

/* ---------- view-once photos ---------- */

/** `once-open` {id}: I open it now (the phone holds the photo already). Refused the second time. */
export async function onceOpen(ctx: Ctx, b: Body) {
  const me = ctx.viewer.kind === 'member' ? ctx.viewer.uid : null
  const doc = isObjectId(b.id) ? await ctx.payload.findByID({ collection: 'chat-messages', id: b.id, depth: 0, overrideAccess: true, disableErrors: true }) : null
  const room = String(doc?.room || ''), gid = groupIdOf(room)
  const mayRead = !!me && (pmMembers(room)?.includes(me) || (!!gid && (await roomAccess(ctx.payload, ctx.viewer, gid))?.status === 'member'))
  if (!doc || doc.deleted || !doc.once || !me || !mayRead || relId(doc.author) === me) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  // in one step in the database: two taps at the same moment open it once
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const took = await (ctx.payload.db as any).collections['chat-messages'].findOneAndUpdate({ _id: doc.id, once: true, onceUntil: { $gt: new Date() }, onceBy: { $ne: me } }, { $push: { onceBy: me } }, { new: true, lean: true })
  if (!took) throw new ChatError(ctx.t('once.err.opened'), 410)
  const opened: string[] = took.onceBy || []
  const all = gid ? (await memberUids(ctx.payload, gid)).every((u) => u === relId(doc.author) || opened.includes(u)) : true
  if (all) await spend(ctx.payload, doc)
  else await ctx.payload.update({ collection: 'chat-messages', id: doc.id, overrideAccess: true, data: {} })   // (tells everyone: hooks)
  return {}
}

/** A view-once photo is over: its file and its key go, the line "Opened" / "Expired" stays. */
async function spend(payload: Payload, doc: ChatMessage) {
  const gone = await dropFiles(payload, doc)
  await payload.update({ collection: 'chat-messages', id: doc.id, overrideAccess: true, data: { cipher: null, ...gone.data, onceUntil: gone.ok ? null : later(3600e3) } })
}

/* ---------- erasing ---------- */
const FILES = [['image', 'chat-images'], ['voice', 'chat-voice'], ['attachment', 'chat-attachments'], ['file', 'chat-files']] as const

/** Delete a message's files. `ok` false: one couldn't be deleted now (storage away): it stays named, to try again. */
export async function dropFiles(payload: Payload, doc: ChatMessage) {
  const data: Partial<Record<(typeof FILES)[number][0], null>> = {}
  let ok = true
  for (const [field, collection] of FILES) {
    const id = relId(doc[field])
    if (!id) continue
    try {
      if (await payload.findByID({ collection, id, depth: 0, overrideAccess: true, disableErrors: true, select: {} as never })) await payload.delete({ collection, id, overrideAccess: true })
      data[field] = null
    } catch (e) {
      ok = false
      payload.logger.error({ err: e, msg: `[timers] ${collection} ${id} not deleted, trying again in an hour` })
    }
  }
  return { ok, data }
}

async function erase(payload: Payload, doc: ChatMessage) {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  if (doc.pollVotes) await (payload.db as any).collections['chat-messages'].updateOne({ _id: doc.id }, { $unset: { pollVotes: 1 } })   // (the collection's hook leaves votes alone)
  const files = await dropFiles(payload, doc)
  await payload.delete({ collection: 'chat-message-edits', where: { message: { equals: String(doc.id) } }, overrideAccess: true })
  await dropTranslations(payload, String(doc.id))
  await payload.update({
    collection: 'chat-messages', id: doc.id, overrideAccess: true,
    data: {
      text: '', cipher: null, sticker: null, preview: null, story: null, reactions: null, lastReact: null, poll: null, pollOptions: null, card: null, pinnedAt: null, onceUntil: null, ...files.data,
      reply: { msgId: null, kind: null, thumb: null, dur: null, author: null, by: null, text: null },
      ...(doc.deleted ? {} : { deleted: true, deletedBy: 'timer', deletedAt: new Date().toISOString() }),
      ...(files.ok ? { erasedAt: new Date().toISOString(), expiresAt: later(KEEP_DAYS * 86400e3) } : { expiresAt: later(3600e3) }),
    },
  })
}

/** Everything whose time has come. One message that fails doesn't hold the others back. */
export async function timersSweep(payload: Payload) {
  const out = { erased: 0, spent: 0, removed: 0 }
  const each = async (where: object, run: (doc: ChatMessage) => Promise<void>) => {
    const failed: string[] = []
    for (;;) {
      const now = new Date().toISOString()
      const due = await payload.find({ collection: 'chat-messages', where: { and: [...(Object.keys(where).map((f) => ({ [f]: { less_than_equal: now } }))), ...(failed.length ? [{ id: { not_in: failed } }] : [])] }, limit: 100, depth: 0, overrideAccess: true })
      for (const doc of due.docs) {
        try { await run(doc) } catch (e) { failed.push(String(doc.id)); payload.logger.error({ err: e, msg: `[timers] message ${doc.id} not erased` }) }
      }
      if (due.docs.length < 100) return
    }
  }
  await each({ expiresAt: 1 }, async (doc) => {
    if (doc.erasedAt) { await payload.delete({ collection: 'chat-messages', id: doc.id, overrideAccess: true }); out.removed++ }
    else { await erase(payload, doc); out.erased++ }
  })
  await each({ onceUntil: 1 }, async (doc) => { await spend(payload, doc); out.spent++ })
  return out
}

/** Start the timer once per server process; with several processes one of them does the work. */
const g = globalThis as unknown as { __ocTimers?: { timer: ReturnType<typeof setInterval>; busy: boolean } }
export function scheduleTimers(payload: Payload) {
  if (g.__ocTimers) return
  const tick = async () => {
    const s = g.__ocTimers
    if (!s || s.busy) return
    s.busy = true
    try { if (await holdLock('timers', EVERY_MS * 2)) await timersSweep(payload) } catch (e) { payload.logger.error({ err: e, msg: '[timers] sweep failed' }) } finally { s.busy = false }
  }
  g.__ocTimers = { timer: setInterval(tick, EVERY_MS), busy: false }
  g.__ocTimers.timer.unref?.()
  setTimeout(tick, 10e3).unref?.()
}
