/*
 * Voice and video calls inside a group. Every phone is linked straight to every other one (WebRTC: encrypted by the
 * phones, DTLS-SRTP), so nothing of the call passes through the server. That is also its limit: each phone sends its
 * sound and picture once per person, so a call holds MAX_PEOPLE people and MAX_CAMERAS cameras.
 *
 *   gcall-start { room, kind }        start one, or go into the one that is on → the group's members get `gcall`
 *   gcall-join { id }                 → who is in it: the newcomer makes a WebRTC offer to each of them
 *   gcall-signal { id, sid, to, … }   offer / answer / candidates for one person → they get `gcallSignal`
 *   gcall-set { id, sid, cam?, mic? } my camera / microphone → the people in the call get `gcall`
 *   gcall-beat { id, sid }            every 20 s; a phone silent for a minute is taken out
 *   gcall-add { id, sid, uids }       ask more of my contacts into a call without a group: their phones ring
 *   gcall-decline { id }              I was asked into one and don't come
 *   gcall-leave { id, sid, stay? }    who started it ends it for everybody (`stay`: their phone dropped out, the others go on);
 *                                     anyone else only leaves, and the last one out ends it
 *
 * `sid` names one visit: a phone that comes back after a crash gets a new one, and the others drop the old link.
 * Who: members of a group who may write in it (not channels, the lounge or match rooms). Phones ring in small groups
 * (RING_GROUP); in larger ones the call only shows in the chat. It leaves one line there, whose date never changes.
 *
 * A call without a group: two people talk (src/chat/calls.ts) and one of them adds a contact (`call-add`, `widen` here).
 * `people` is then who was asked into it: they alone see it and may come in. `rings`: whose phone rings now, and who asked
 * them. Its room is a name nobody else has (`g:call-…`: it starts like a group's, so an app that doesn't know these calls
 * still rings and joins). No line in any chat, and it ends when one person is left and no phone rings.
 */
import { randomUUID } from 'crypto'
import type { Payload } from 'payload'
import { liveCalls, iceServers } from './calls'
import { holdLock } from './cluster'
import { isObjectId, profilesFor } from './data'
import { takenHere } from './devices'
import { groupIdOf, groupRoom, memberUids, postsBy, roomAccess } from './groups'
import { broadcast, toUid } from './hub'
import { joinedGroups } from './media-policy'
import { pairsOf } from './pm'
import { pushToMember } from './push'
import { ChatError, needPoster, type Ctx } from './service'
import { logChange } from './sync'

export const MAX_PEOPLE = 8
export const MAX_CAMERAS = 4
export const RING_GROUP = 32
const RING_MS = 45_000
export const SILENT_MS = 60_000
const SWEEP_MS = 20_000
const SDP_MAX = 20_000

type Body = Record<string, unknown>
type Person = { uid: string; sid: string; cam: boolean; mic: boolean; beat: number }
type Ring = { uid: string; by: string; at: number }
type Doc = {
  people?: string[] | null; rings?: Ring[] | null
  _id: unknown; room: string; starter?: unknown; kind: 'voice' | 'video'; status: 'live' | 'ended'; live?: Person[]; joined?: string[]; rung?: string[]
  talkedAt?: Date | string | null; endedAt?: Date | string | null; duration?: number; line?: string; hiddenFor?: string[]; createdAt: Date | string
}
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const ms = (d: Date | string) => new Date(d).getTime()
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const model = (payload: Payload): any => (payload.db as any).collections['group-calls']
const lean = { new: true, lean: true }

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return ctx.viewer.uid
}

/** the room as the phones name it */
const roomOf = (c: Doc) => (c.people ? c.room : groupRoom(c.room))
/** whose phone rings now (a call without a group) */
const ringing = (c: Doc) => (c.rings || []).filter((r) => r.at > Date.now() - RING_MS)
/** everybody whose name and picture a phone needs to draw it */
const facesOf = (payload: Payload, c: Doc) => profilesFor(payload, [...(c.live || []).map((p) => p.uid), ...(c.starter ? [String(c.starter)] : []), ...(c.people || [])])

/** A call as the phones get it. */
const wire = (c: Doc) => ({
  id: String(c._id), room: roomOf(c), kind: c.kind, by: c.starter ? String(c.starter) : null, at: ms(c.createdAt), status: c.status,
  people: (c.live || []).map(({ uid, sid, cam, mic }) => ({ uid, sid, cam, mic })),
  ...(c.talkedAt ? { since: ms(c.talkedAt) } : {}),
  ...(c.status === 'ended' ? { duration: c.duration || 0 } : {}),
  ...(c.people ? { invited: c.people, ringing: c.status === 'live' ? ringing(c).map(({ uid, by }) => ({ uid, by })) : [] } : {}),
})

/** Tell the group (or who was asked in) who is in the call now (or that it is over). `ring`: these phones ring. */
async function tell(payload: Payload, c: Doc, ring: string[] = []) {
  const uids = c.people || (await memberUids(payload, c.room))
  const profiles = await facesOf(payload, c)
  const rung = new Set(ring), event = { type: 'gcall', call: wire(c), profiles }
  if (ring.length) broadcast({ ...event, ring: true }, { uids: ring })
  broadcast(event, { uids: uids.filter((u) => !rung.has(u)) })
}

const mine = (id: unknown, uid: string, sid: string) => ({ _id: id, status: 'live', live: { $elemMatch: { uid, sid } } })

/** The call that is on in a room, without the phones that went silent. */
async function liveIn(payload: Payload, gid: string): Promise<Doc | null> {
  const c = (await model(payload).findOne({ room: gid, status: 'live' }).lean()) as Doc | null
  return c ? tidy(payload, c) : null
}

/** Take out the phones that stopped checking in. Null: nobody was left and the call is over. */
async function tidy(payload: Payload, was: Doc): Promise<Doc | null> {
  const before = Date.now() - SILENT_MS, c = await ringsOver(payload, was)
  if (!c) return null
  if ((c.live || []).length && !(c.live || []).some((p) => p.beat < before)) return c
  const now = (await model(payload).findOneAndUpdate({ _id: c._id, status: 'live' }, { $pull: { live: { beat: { $lt: before } } } }, lean)) as Doc | null
  if (!now) return null
  if (await nobodyLeft(payload, now)) return null
  await tell(payload, now)
  return now
}

async function load(ctx: Ctx, id: unknown): Promise<Doc> {
  const cid = str(id, 40)
  const c = isObjectId(cid) ? ((await model(ctx.payload).findById(cid).lean()) as Doc | null) : null
  const mayIn = !!c && (c.people ? c.people.includes(ctx.viewer.uid as string) : (await roomAccess(ctx.payload, ctx.viewer, c.room))?.status === 'member')
  if (!c || !mayIn) throw new ChatError(ctx.t('calls.err.gone'), 404)
  return c
}

/** Which of these people are in a group call now. */
export async function inGroupCall(payload: Payload, uids: string[]): Promise<Set<string>> {
  const res = (await model(payload).find({ status: 'live', live: { $elemMatch: { uid: { $in: uids }, beat: { $gte: Date.now() - SILENT_MS } } } }).lean()) as Doc[]
  const on = new Set(res.flatMap((c) => (c.live || []).filter((p) => p.beat >= Date.now() - SILENT_MS).map((p) => p.uid)))
  return new Set(uids.filter((u) => on.has(u)))
}

/** One call at a time: not while I talk one-to-one; another group's call is left. */
async function freeMe(ctx: Ctx, me: string, but: string | null) {
  if ((await liveCalls(ctx.payload, [me])).length) throw new ChatError(ctx.t('calls.err.inCall'), 409)
  await leaveAll(ctx.payload, me, { but })
}

/** Turn my camera on if there is room for one more picture. */
async function takeCamera(payload: Payload, c: Doc, uid: string, sid: string): Promise<Doc | null> {
  const on = { $size: { $filter: { input: '$live', cond: { $and: ['$$this.cam', { $ne: ['$$this.uid', uid] }] } } } }
  return model(payload).findOneAndUpdate({ ...mine(c._id, uid, sid), $expr: { $lt: [on, MAX_CAMERAS] } }, { $set: { 'live.$.cam': true } }, lean)
}

/** What a phone needs to take part. */
async function entry(ctx: Ctx, c: Doc, sid: string) {
  const me = ctx.viewer.uid as string
  return { call: wire(c), sid, iceServers: iceServers(me), profiles: await facesOf(ctx.payload, c) }
}

/** `gcall-start` {room, kind}: start a call in a group, or go into the one that is on. */
export async function gcallStart(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const { payload } = ctx, me = needMember(ctx), gid = groupIdOf(str(b.room, 60))
  const acc = gid ? await roomAccess(payload, ctx.viewer, gid) : null
  if (!gid || !acc || acc.status !== 'member' || acc.room.kind === 'channel') throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const kind = b.kind === 'video' ? 'video' : 'voice'
  const on = await liveIn(payload, gid)
  if (on) return enter(ctx, on, kind === 'video')
  // (who may not write there doesn't start one either, and is in those the others start)
  if (!acc.canPost) throw new ChatError(ctx.t(postsBy(acc.room) === 'admins' && !acc.isAdmin ? 'groups.err.adminsOnly' : 'chat.err.notAllowed'), 403)
  await freeMe(ctx, me, null)

  const members = (await memberUids(payload, gid)).filter((u) => u !== me)
  const rung = members.length < RING_GROUP ? await ringable(payload, gid, me, members) : []
  const sid = randomUUID(), first: Person = { uid: me, sid, cam: kind === 'video', mic: true, beat: Date.now() }
  let id: string
  try {
    const made = await payload.create({ collection: 'group-calls', overrideAccess: true, data: { key: gid, room: gid, starter: me, kind, status: 'live', live: [first] as never, joined: [me], rung } })
    id = String(made.id)
  } catch (e) {
    // someone else started one at the same moment: go into theirs
    const theirs = await liveIn(payload, gid)
    if (theirs) return enter(ctx, theirs, kind === 'video')
    throw e
  }
  const line = await payload.create({
    collection: 'chat-messages', overrideAccess: true,
    data: { room: groupRoom(gid), author: me, text: ctx.t(kind === 'video' ? 'gcall.video' : 'gcall.voice'), note: { k: 'call', s: 0, id, kind, live: true } },
  })
  const c = (await model(payload).findOneAndUpdate({ _id: id }, { $set: { line: String(line.id) } }, lean)) as Doc
  await tell(payload, c, rung)
  const name = String(acc.room.name || '').slice(0, 40)
  for (const uid of rung) {
    void pushToMember(payload, uid, { call: true, title: name, body: ctx.t(kind === 'video' ? 'calls.push.video' : 'calls.push.voice'), i18n: { key: kind === 'video' ? 'calls.push.video' : 'calls.push.voice', vars: {} }, tag: 'call:' + id, data: { kind: 'call', id, from: groupRoom(gid), ...(acc.room.gradient ? { tint: String(acc.room.gradient) } : {}), name, video: kind === 'video' ? '1' : '0' } })
  }
  return entry(ctx, c, sid)
}

/** Whose phone rings: not those who muted the group, nor where one blocked the other. */
async function ringable(payload: Payload, gid: string, me: string, uids: string[]) {
  if (!uids.length) return []
  const { blocked } = await pairsOf(payload, me)
  const res = await payload.find({ collection: 'members', where: { id: { in: uids } }, pagination: false, depth: 0, overrideAccess: true, select: { pushMuted: true, status: true } })
  return res.docs.filter((m) => m.status !== 'banned' && !blocked.has(String(m.id)) && !(Array.isArray(m.pushMuted) && (m.pushMuted as unknown[]).includes(groupRoom(gid)))).map((m) => String(m.id))
}

/** `gcall-join` {id, video?} */
export async function gcallJoin(ctx: Ctx, b: Body) {
  needPoster(ctx)
  needMember(ctx)
  const c = await load(ctx, b.id)
  const on = c.status === 'live' ? await tidy(ctx.payload, c) : null
  if (!on) throw new ChatError(ctx.t('calls.err.gone'), 410)
  const r = await enter(ctx, on, b.video === true)
  await takenHere(ctx, needMember(ctx), String(on._id))
  return r
}

async function enter(ctx: Ctx, c: Doc, video: boolean) {
  const { payload } = ctx, me = needMember(ctx), sid = randomUUID()
  await freeMe(ctx, me, String(c._id))
  const seat: Person = { uid: me, sid, cam: false, mic: true, beat: Date.now() }
  // already in it (the app was closed and opened again): the same seat, a new visit
  let now = (await model(payload).findOneAndUpdate({ _id: c._id, status: 'live', 'live.uid': me }, { $set: { 'live.$': seat }, $pull: { rings: { uid: me } } }, lean)) as Doc | null
  now ||= (await model(payload).findOneAndUpdate(
    { _id: c._id, status: 'live', 'live.uid': { $ne: me }, [`live.${MAX_PEOPLE - 1}`]: { $exists: false } },
    { $push: { live: seat }, $addToSet: { joined: me }, $pull: { rings: { uid: me } } }, lean)) as Doc | null
  if (!now) {
    const still = (await model(payload).findById(c._id).lean()) as Doc | null
    if (still?.status === 'live') throw new ChatError(ctx.t('gcall.err.full', { n: MAX_PEOPLE }), 409)
    throw new ChatError(ctx.t('calls.err.gone'), 410)
  }
  if (!now.talkedAt && (now.live || []).length > 1) now = ((await model(payload).findOneAndUpdate({ _id: c._id, talkedAt: null }, { $set: { talkedAt: new Date() } }, lean)) as Doc | null) || now
  if (video) now = (await takeCamera(payload, now, me, sid)) || now
  await tell(payload, now)
  return entry(ctx, now, sid)
}

/** `gcall-get` {id}: the call as it is now (the app opened from the ringing notification). */
export async function gcallGet(ctx: Ctx, b: Body) {
  needMember(ctx)
  const c = await load(ctx, b.id)
  return { call: wire(c), profiles: await facesOf(ctx.payload, c) }
}

/** `gcall-beat` {id, sid}: I'm still here. `gone`: this visit is over (come in again if the call is on). */
export async function gcallBeat(ctx: Ctx, b: Body) {
  const me = needMember(ctx), id = str(b.id, 40)
  const c = isObjectId(id) ? ((await model(ctx.payload).findOneAndUpdate(mine(id, me, str(b.sid, 60)), { $set: { 'live.$.beat': Date.now() } }, lean)) as Doc | null) : null
  return c ? { gone: false, call: wire(c) } : { gone: true }
}

/** `gcall-set` {id, sid, cam?, mic?}: what the others see of me. */
export async function gcallSet(ctx: Ctx, b: Body) {
  const me = needMember(ctx), sid = str(b.sid, 60), { payload } = ctx
  let c = await load(ctx, b.id)
  if (b.cam === true) {
    const took = await takeCamera(payload, c, me, sid)
    if (!took && (await model(payload).exists(mine(c._id, me, sid)))) throw new ChatError(ctx.t('gcall.err.cameras', { n: MAX_CAMERAS }), 409)
    if (took) c = took
  }
  const set = { ...(b.cam === false ? { 'live.$.cam': false } : {}), ...(typeof b.mic === 'boolean' ? { 'live.$.mic': b.mic } : {}) }
  if (Object.keys(set).length) c = ((await model(payload).findOneAndUpdate(mine(c._id, me, sid), { $set: set }, lean)) as Doc | null) || c
  if (!(c.live || []).some((p) => p.uid === me && p.sid === sid)) throw new ChatError(ctx.t('calls.err.gone'), 410)
  broadcast({ type: 'gcall', call: wire(c), profiles: {} }, { uids: (c.live || []).map((p) => p.uid) })
  return { call: wire(c) }
}

/** `gcall-signal` {id, sid, to, toSid, sdp?, sdpType?, candidates?}: passed to one person in the call, never stored. */
export async function gcallSignal(ctx: Ctx, b: Body) {
  const me = needMember(ctx), to = str(b.to, 40), sid = str(b.sid, 60), toSid = str(b.toSid, 60), id = str(b.id, 40)
  const c = isObjectId(id) ? ((await model(ctx.payload).findOne(mine(id, me, sid)).lean()) as Doc | null) : null
  if (!c) throw new ChatError(ctx.t('calls.err.gone'), 410)
  if (to === me || !(c.live || []).some((p) => p.uid === to && p.sid === toSid)) return { sent: false }   // (they just left, or came back: `gcall` says so)
  const sdp = str(b.sdp, SDP_MAX + 1)
  if (sdp && (sdp.length > SDP_MAX || !sdp.startsWith('v=0'))) throw new ChatError(ctx.t('calls.err.sdp'))
  const candidates = (Array.isArray(b.candidates) ? b.candidates : []).slice(0, 20).filter((x) => x && typeof x === 'object' && typeof (x as Body).candidate === 'string' && ((x as Body).candidate as string).length < 1000)
  if (!sdp && !candidates.length) return { sent: false }
  broadcast({ type: 'gcallSignal', id, from: me, sid, toSid, ...(sdp ? { sdp, sdpType: b.sdpType === 'answer' ? 'answer' : 'offer' } : {}), ...(candidates.length ? { candidates } : {}) }, toUid(to))
  return { sent: true }
}

/**
 * `gcall-leave` {id, sid, stay?}: I hang up. Who started the call ends it for everybody, also when the server had just taken
 * their silent phone out; not from an old visit while they are in it with a new one. `stay`: nobody hung up (no
 * connection, alone too long), so the call goes on without them. Anyone else only leaves.
 */
export async function gcallLeave(ctx: Ctx, b: Body) {
  const me = needMember(ctx), id = str(b.id, 40), sid = str(b.sid, 60)
  if (!isObjectId(id)) return {}
  const ends = b.stay !== true && (await close(ctx.payload, id, { starter: me, $or: [{ live: { $elemMatch: { uid: me, sid } } }, { 'live.uid': { $ne: me } }] }))
  if (!ends) await takeOut(ctx.payload, id, { uid: me, sid })
  return {}
}

async function takeOut(payload: Payload, id: unknown, who: { uid: string; sid?: string }) {
  const c = (await model(payload).findOneAndUpdate({ _id: id, status: 'live', live: { $elemMatch: who } }, { $pull: { live: who } }, lean)) as Doc | null
  if (!c || (await nobodyLeft(payload, c))) return
  await tell(payload, c)
}

/** Out of every call (`room`: of that room only; `but`: except that one): left the group, joined another call, account gone. */
export async function leaveAll(payload: Payload, uid: string, o: { room?: string; but?: string | null } = {}) {
  const on = (await model(payload).find({ status: 'live', 'live.uid': uid, ...(o.room ? { room: o.room } : {}) }).lean()) as Doc[]
  for (const c of on) if (String(c._id) !== o.but) await takeOut(payload, c._id, { uid })
}

/** The room is gone: its call ends for everybody. */
export async function endRoomCall(payload: Payload, gid: string) {
  const c = (await model(payload).findOne({ room: gid, status: 'live' }).lean()) as Doc | null
  if (c) await close(payload, c._id, {})
}

/** Nobody is left: the call is over. Someone coming in at that moment keeps it alive. Without a group also when one
 *  person is left and no phone rings: nobody else can come by themselves. */
async function nobodyLeft(payload: Payload, c: Doc) {
  if (!(c.live || []).length) return close(payload, c._id, { live: { $size: 0 } })
  if (!c.people || (c.live || []).length > 1 || ringing(c).length) return false
  return close(payload, c._id, { 'live.1': { $exists: false }, rings: { $not: { $elemMatch: { at: { $gt: Date.now() - RING_MS } } } } })
}

/** The call is over for everybody, if `when` is still true: one step in the database. False: it wasn't, or it was over. */
async function close(payload: Payload, id: unknown, when: Record<string, unknown>): Promise<boolean> {
  const was = (await model(payload).findOne({ _id: id, status: 'live', ...when }).lean()) as Doc | null
  if (!was) return false
  const end = Date.now(), duration = was.talkedAt ? Math.max(1, Math.round((end - ms(was.talkedAt)) / 1000)) : 0
  const c = (await model(payload).findOneAndUpdate({ _id: id, status: 'live', ...when }, { $set: { status: 'ended', live: [], ...(was.people ? { rings: [] } : {}), key: `${was.room}:${id}`, endedAt: new Date(end), duration } }, lean)) as Doc | null
  if (!c) return false
  await tell(payload, c)
  const joined = c.joined || [], missed = (c.rung || []).filter((u) => !joined.includes(u))
  if (c.line && (await payload.findByID({ collection: 'chat-messages', id: c.line, depth: 0, overrideAccess: true, disableErrors: true, select: {} as never }))) {
    await payload.update({ collection: 'chat-messages', id: c.line, overrideAccess: true, data: { note: { k: 'call', s: duration, id: String(id), kind: c.kind, n: joined.length } } })
  }
  // still ringing somewhere: stop (after that the phone has given up by itself)
  if (was.people) for (const r of ringing(was)) missedPush(payload, c, r)
  else if (end - ms(c.createdAt) < RING_MS && missed.length) {
    const room = await payload.findByID({ collection: 'chat-rooms', id: c.room, depth: 0, overrideAccess: true, disableErrors: true, select: { name: true } })
    const key = c.kind === 'video' ? 'calls.push.missedVideo' : 'calls.push.missedVoice'
    for (const uid of missed) void pushToMember(payload, uid, { title: String(room?.name || ''), body: '', i18n: { key, vars: {} }, tag: 'call:' + id, data: { kind: 'missedCall', id: String(id), from: groupRoom(c.room), room: groupRoom(c.room) } })
  }
  for (const uid of new Set([...joined, ...missed])) await logChange(payload, 'u:' + uid, 'calls', String(id))
  return true
}

// ---- a call without a group ----
/** Who of these can be rung: my contacts only; `busy`: those who are in a call. */
async function invitable(ctx: Ctx, me: string, b: Body, here: Set<string>) {
  const { payload } = ctx
  const uids = [...new Set((Array.isArray(b.uids) ? b.uids : []).map((u) => str(u, 40)).filter(isObjectId))].filter((u) => u !== me && !here.has(u))
  if (!uids.length) throw new ChatError(ctx.t('chat.err.notAllowed'))
  if (here.size + uids.length > MAX_PEOPLE) throw new ChatError(ctx.t('gcall.err.full', { n: MAX_PEOPLE }), 409)
  const { contacts } = await pairsOf(payload, me)
  const found = await payload.find({ collection: 'members', where: { id: { in: uids } }, pagination: false, depth: 0, overrideAccess: true, select: { status: true, displayName: true } })
  const people = new Map(found.docs.filter((m) => m.status !== 'banned').map((m) => [String(m.id), String(m.displayName || '')]))
  if (uids.some((u) => !contacts.has(u) || !people.has(u))) throw new ChatError(ctx.t('calls.err.notContact'), 403)
  const inOne = (await liveCalls(payload, uids)).flatMap((c) => [c.caller, c.callee].map((x) => String(x && typeof x === 'object' ? x.id : x)))
  const taken = new Set([...inOne, ...(await inGroupCall(payload, uids))])
  const free = uids.filter((u) => !taken.has(u)), busy = uids.filter((u) => taken.has(u))
  if (!free.length) throw new ChatError(ctx.t('gcall.err.busy', { name: busy.map((u) => people.get(u)).join(', ') }), 409)
  return { free, busy }
}

/** Ring these people into it. Null: it is over. */
async function ringThem(ctx: Ctx, id: unknown, uids: string[]): Promise<Doc | null> {
  const { payload } = ctx, by = ctx.viewer.uid as string, at = Date.now()
  const c = (await model(payload).findOneAndUpdate(
    { _id: id, status: 'live', people: { $exists: true } },
    { $push: { rings: { $each: uids.map((uid) => ({ uid, by, at })) } }, $addToSet: { people: { $each: uids }, rung: { $each: uids } } }, lean)) as Doc | null
  if (!c) return null
  await tell(payload, c, uids)
  setTimeout(() => { void (async () => {
    const now = (await model(payload).findOne({ _id: id, status: 'live' }).lean()) as Doc | null
    if (now) await ringsOver(payload, now)
  })().catch((e) => payload.logger.error({ err: e, msg: '[group-calls] a ring could not be ended' })) }, RING_MS + 100).unref?.()
  const name = (ctx.member?.displayName || '').slice(0, 40), video = c.kind === 'video', key = video ? 'calls.push.video' : 'calls.push.voice'
  for (const uid of uids) {
    void pushToMember(payload, uid, { call: true, face: by, title: name, body: ctx.t(key), i18n: { key, vars: {} }, tag: 'call:' + id, data: { kind: 'call', id: String(id), from: roomOf(c), name, video: video ? '1' : '0' } })
  }
  return c
}

/** Phones that rang long enough stop (this process's timer, or the sweep). Null: the call ended with that. */
async function ringsOver(payload: Payload, c: Doc): Promise<Doc | null> {
  const over = (c.rings || []).filter((r) => r.at <= Date.now() - RING_MS)
  if (!over.length) return c
  let now: Doc | null = null
  for (const r of over) {
    const next = (await model(payload).findOneAndUpdate({ _id: c._id, status: 'live', rings: { $elemMatch: { uid: r.uid, at: r.at } } }, { $pull: { rings: { uid: r.uid, at: r.at } } }, lean)) as Doc | null
    if (next) { now = next; missedPush(payload, next, r) }
  }
  if (!now) return (await model(payload).findOne({ _id: c._id, status: 'live' }).lean()) as Doc | null
  if (await nobodyLeft(payload, now)) return null
  await tell(payload, now)
  return now
}

/** "Missed voice call" from who asked them in; it opens their private chat. */
function missedPush(payload: Payload, c: Doc, r: Ring) {
  void (async () => {
    const m = await payload.findByID({ collection: 'members', id: r.by, depth: 0, overrideAccess: true, disableErrors: true, select: { displayName: true } })
    const key = c.kind === 'video' ? 'calls.push.missedVideo' : 'calls.push.missedVoice'
    await pushToMember(payload, r.uid, { title: String(m?.displayName || ''), body: '', i18n: { key, vars: {} }, tag: 'call:' + c._id, data: { kind: 'missedCall', id: String(c._id), from: roomOf(c), room: 'pm:' + r.by } })
  })().catch((e) => payload.logger.error({ err: e, msg: '[group-calls] a missed call was not told' }))
}

/**
 * A one-to-one call becomes a call of several people (`call-add`): both are in it at once, the new ones ring. The clock
 * goes on, and who started the first call is who started this one. `claim`: ends the one-to-one call, once.
 */
export async function widen(ctx: Ctx, b: Body, o: { other: string; starter: string; kind: 'voice' | 'video'; since: Date; claim: (id: string) => Promise<boolean> }) {
  const { payload } = ctx, me = needMember(ctx)
  const { free, busy } = await invitable(ctx, me, b, new Set([me, o.other]))
  const sid = randomUUID(), room = 'g:call-' + randomUUID(), beat = Date.now()
  // (the other one's seat is kept until their phone comes over: `gcall-join` gives it a visit of its own)
  const live: Person[] = [{ uid: me, sid, cam: b.cam === true, mic: b.mic !== false, beat }, { uid: o.other, sid: randomUUID(), cam: false, mic: true, beat }]
  const made = await payload.create({ collection: 'group-calls', overrideAccess: true, data: { key: room, room, starter: o.starter, kind: o.kind, status: 'live', live: live as never, joined: [me, o.other], rung: [], people: [me, o.other], rings: [], talkedAt: o.since.toISOString() } })
  const id = String(made.id)
  if (!(await o.claim(id))) {
    await payload.delete({ collection: 'group-calls', id, overrideAccess: true })
    throw new ChatError(ctx.t('calls.err.gone'), 410)
  }
  const c = await ringThem(ctx, id, free)
  if (!c) throw new ChatError(ctx.t('calls.err.gone'), 410)
  return { ...(await entry(ctx, c, sid)), busy }
}

/** `gcall-add` {id, sid, uids}: more of my contacts into a call without a group that I'm in. */
export async function gcallAdd(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const me = needMember(ctx), was = await load(ctx, b.id)
  if (!was.people) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const on = was.status === 'live' ? await tidy(ctx.payload, was) : null
  if (!on || !(on.live || []).some((p) => p.uid === me && p.sid === str(b.sid, 60))) throw new ChatError(ctx.t('calls.err.gone'), 410)
  const { free, busy } = await invitable(ctx, me, b, new Set([...(on.live || []), ...ringing(on)].map((p) => p.uid)))
  const c = await ringThem(ctx, on._id, free)
  if (!c) throw new ChatError(ctx.t('calls.err.gone'), 410)
  return { call: wire(c), busy }
}

/** `gcall-decline` {id}: I don't come. Who is in it sees it; my other phones stop ringing. In a group: nobody waits for one phone. */
export async function gcallDecline(ctx: Ctx, b: Body) {
  const me = needMember(ctx), c = await load(ctx, b.id)
  if (!c.people) return {}
  const now = (await model(ctx.payload).findOneAndUpdate({ _id: c._id, status: 'live', 'rings.uid': me }, { $pull: { rings: { uid: me } } }, lean)) as Doc | null
  if (!now) return {}
  await takenHere(ctx, me, String(c._id))
  if (!(await nobodyLeft(ctx.payload, now))) await tell(ctx.payload, now)
  return {}
}

/** The calls that are on in my groups, and those I was asked into (first event of a connection). */
export async function liveGroupCalls(payload: Payload, uid: string) {
  const groups = await joinedGroups(payload, uid)
  const res = (await model(payload).find({ status: 'live', $or: [{ room: { $in: [...groups] } }, { people: uid }], live: { $elemMatch: { beat: { $gte: Date.now() - SILENT_MS } } } }).lean()) as Doc[]
  return res.map(wire)
}

/** Group calls I took part in or that rang here, for my call history. `before` / `after`: the page's edges (ms). */
export async function groupHistory(payload: Payload, uid: string, before: number, after: number, limit: number) {
  const res = (await model(payload).find({
    status: 'ended', hiddenFor: { $ne: uid }, $or: [{ joined: uid }, { rung: uid }],
    ...(before || after ? { createdAt: { ...(before ? { $lt: new Date(before) } : {}), ...(after ? { $gte: new Date(after) } : {}) } } : {}),
  }).sort({ createdAt: -1 }).limit(limit).lean()) as Doc[]
  return res.map((c) => ({ id: String(c._id), room: roomOf(c), ...(c.people ? { invited: c.people } : {}), kind: c.kind, by: c.starter ? String(c.starter) : null, at: ms(c.createdAt), duration: c.duration || 0, joined: (c.joined || []).length, missed: !(c.joined || []).includes(uid) }))
}
export async function hideFromHistory(payload: Payload, uid: string, ids: string[]): Promise<number> {
  const r = await model(payload).updateMany({ _id: { $in: ids }, $or: [{ joined: uid }, { rung: uid }] }, { $addToSet: { hiddenFor: uid } })
  return Number(r.matchedCount) || 0
}
/** The account goes: out of its calls, and its id out of the old ones. */
export async function forgetInCalls(payload: Payload, uid: string) {
  await leaveAll(payload, uid)
  await model(payload).updateMany({ $or: [{ joined: uid }, { rung: uid }, { hiddenFor: uid }, { people: uid }] }, { $pull: { joined: uid, rung: uid, hiddenFor: uid, people: uid, rings: { uid } } })
  await model(payload).updateMany({ starter: uid }, { $unset: { starter: 1 } })
}

/** Phones that vanished (battery, crash) leave their calls. Once per process; one of several does the work. */
export async function groupCallsSweep(payload: Payload) {
  const on = (await model(payload).find({ status: 'live' }).lean()) as Doc[]
  for (const c of on) await tidy(payload, c)
}
const g = globalThis as unknown as { __ocGroupCalls?: { timer: ReturnType<typeof setInterval>; busy: boolean } }
export function scheduleGroupCalls(payload: Payload) {
  if (g.__ocGroupCalls) return
  const tick = async () => {
    const s = g.__ocGroupCalls
    if (!s || s.busy) return
    s.busy = true
    try { if (await holdLock('group-calls', SWEEP_MS * 2)) await groupCallsSweep(payload) } catch (e) { payload.logger.error({ err: e, msg: '[group-calls] sweep failed' }) } finally { s.busy = false }
  }
  g.__ocGroupCalls = { timer: setInterval(tick, SWEEP_MS), busy: false }
  g.__ocGroupCalls.timer.unref?.()
}
