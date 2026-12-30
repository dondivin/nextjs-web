import type { Payload } from 'payload'
import { isObjectId } from './data'
import { groupIdOf, roomAccess } from './groups'
import { tellMessage } from './hooks'
import { findPair, pmMembers } from './pm'
import { ChatError, createMessage, needPoster, prepareSend, type Ctx } from './service'
import { logChange } from './sync'

/*
 * Polls: a message whose text is the question, with 2–12 answers to choose from.
 *  - The question is the message's `text`: older apps, notifications, quotes, search and moderation need nothing new.
 *  - Where: private chats, groups and channels, by whoever may post there; the lounge and the match rooms by the team.
 *  - End-to-end encrypted chats: question and answers are inside the sealed message; a vote is sealed too, with a key that
 *    travels in that message. The server knows who voted, not for what.
 *  - A vote is one key of `pollVotes`, written alone in the database (never the whole message): two people voting at the
 *    same moment both count.
 *  - No edits (a changed question would change what people voted for), no forwarding.
 */
export const POLL_QUESTION_MAX = 250
export const POLL_OPTION_MAX = 100
export const POLL_OPTIONS = [2, 12] as const
const SEALED_VOTE = /^[A-Za-z0-9+/=]{20,600}$/

type Body = Record<string, unknown>

/** The answers as they are stored: trimmed, none empty, none twice. */
function optionsOf(ctx: Ctx, v: unknown): string[] {
  const list = (Array.isArray(v) ? v : []).filter((x): x is string => typeof x === 'string').map((x) => x.trim().replace(/\s+/g, ' ')).filter(Boolean)
  if (list.length < POLL_OPTIONS[0] || list.length > POLL_OPTIONS[1]) throw new ChatError(ctx.t('poll.err.count', { min: POLL_OPTIONS[0], max: POLL_OPTIONS[1] }))
  if (list.some((x) => x.length > POLL_OPTION_MAX)) throw new ChatError(ctx.t('chat.err.tooLong', { n: POLL_OPTION_MAX }))
  if (new Set(list.map((x) => x.toLowerCase())).size !== list.length) throw new ChatError(ctx.t('poll.err.same'))
  return list
}

/** `send` with `poll` {options, multi}; the question is `text`. (In an encrypted chat: src/chat/e2ee.ts, sendSealed.) */
export async function sendPoll(ctx: Ctx, b: Body) {
  const text = (typeof b.text === 'string' ? b.text : '').trim(), poll = (b.poll && typeof b.poll === 'object' ? b.poll : {}) as Body
  if (!text) throw new ChatError(ctx.t('poll.err.question'))
  if (text.length > POLL_QUESTION_MAX) throw new ChatError(ctx.t('chat.err.tooLong', { n: POLL_QUESTION_MAX }))
  const options = optionsOf(ctx, poll.options)
  const p = await prepareSend(ctx, b, text, { also: options })
  if (!pollsIn(ctx, p.room)) throw new ChatError(ctx.t('poll.err.notHere'), 403)
  return createMessage(ctx, b, p, text, undefined, undefined, { poll: { multi: poll.multi === true, n: options.length }, options })
}

/** may this person start a poll in [room] (they may post there: prepareSend) */
const pollsIn = (ctx: Ctx, room: string) => room.startsWith('pm:') || !!groupIdOf(room) || (ctx.viewer.kind === 'staff' && !room.startsWith('dm:'))

/** `poll-vote` {id, choice: [0, 2]} or, for a sealed poll, {id, sealed}. The whole choice each time; `choice: []` takes it back. */
export async function pollVote(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const me = ctx.viewer.uid as string
  const doc = isObjectId(b.id) ? await ctx.payload.findByID({ collection: 'chat-messages', id: b.id, depth: 0, overrideAccess: true, disableErrors: true }) : null
  const poll = doc?.poll as { multi?: boolean; n?: number } | null | undefined
  if (!doc || !poll || doc.deleted || (doc.expiresAt && Date.parse(doc.expiresAt) <= Date.now()) || !(await mayVote(ctx, String(doc.room)))) throw new ChatError(ctx.t('poll.err.gone'), 404)
  let vote: string | null
  if (doc.cipher && b.sealed !== undefined) {
    if (typeof b.sealed !== 'string' || !SEALED_VOTE.test(b.sealed)) throw new ChatError(ctx.t('e2ee.err.cipher'))
    vote = b.sealed
  } else {
    const c = Array.isArray(b.choice) ? [...new Set(b.choice)] : null
    if (!c || (doc.cipher && c.length) || c.some((x) => !Number.isInteger(x) || (x as number) < 0 || (x as number) >= Number(poll.n)) || (c.length > 1 && !poll.multi)) throw new ChatError(ctx.t('poll.err.gone'))
    vote = c.length ? (c as number[]).sort((x, y) => x - y).join(',') : null
  }
  // this person's vote alone, in one step in the database
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const model = (ctx.payload.db as any).collections['chat-messages'], key = `pollVotes.${me}`, updatedAt = new Date()
  const r = await model.updateOne({ _id: doc.id, deleted: { $ne: true } }, vote === null ? { $unset: { [key]: 1 }, $set: { updatedAt } } : { $set: { [key]: vote, updatedAt } })
  if (!r.matchedCount) throw new ChatError(ctx.t('poll.err.gone'), 404)
  await logChange(ctx.payload, String(doc.room), 'msg', String(doc.id))   // (phones that are offline now: sync)
  tellSoon(ctx.payload, String(doc.id))
  return {}
}

async function mayVote(ctx: Ctx, room: string) {
  const me = ctx.viewer.uid as string, pair = pmMembers(room), gid = groupIdOf(room)
  if (room.startsWith('pm:')) return !!pair && pair.includes(me) && (await findPair(ctx.payload, pair[0], pair[1]))?.status === 'accepted'
  if (gid) return ctx.viewer.kind === 'staff' || (await roomAccess(ctx.payload, ctx.viewer, gid))?.status === 'member'
  return !room.startsWith('dm:')
}

/** Everyone in the chat gets the new count; many votes in the same moment go as one (each carries the whole list). */
const soon = new Set<string>()
const TELL_MS = 400
function tellSoon(payload: Payload, id: string) {
  if (soon.has(id)) return
  soon.add(id)
  setTimeout(async () => {
    soon.delete(id)
    try {
      const doc = await payload.findByID({ collection: 'chat-messages', id, depth: 0, overrideAccess: true, disableErrors: true })
      if (doc) await tellMessage(payload, doc)
    } catch (e) {
      payload.logger.error({ err: e, msg: `[polls] votes of ${id} not broadcast` })
    }
  }, TELL_MS)
}
