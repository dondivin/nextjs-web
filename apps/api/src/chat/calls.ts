/*
 * 1-to-1 voice and video calls between members with an accepted private chat. The call goes phone to phone (WebRTC: the
 * media is encrypted by the phones, DTLS-SRTP); the server rings, relays the connection details (SDP offer / answer, ICE
 * candidates) over the live stream, gives the STUN / TURN servers, and keeps the call history.
 *
 *   caller: call-start { to, kind, sdp }       → callee gets `call` (live + a ringing push)
 *   callee: call-ring { id }                   → caller gets `callState` ringing (the phone is ringing)
 *   callee: call-answer { id, sdp }            → caller gets `callAnswer`
 *   both:   call-ice { id, candidates }        → the other gets `callIce`;  call-update { id, sdp, sdpType } → `callSdp`
 *   either: call-end { id, reason }            → both get `callEnd` { status, duration }
 *   either: call-add { id, uids, cam?, mic? }  → more people: the call becomes one of several people without a group
 *                                       (`widen` in group-calls.ts) and the other phone gets `callMoved` { id, to }: it goes into `to`
 *                                       (`gcall-join`). Only when both apps said they can (`adds` in call-start / call-answer).
 * Not answered in 45 s → missed. A call that ends leaves a line in the private chat ("Missed voice call", "Video call · 3:12").
 *
 * TURN (calls between networks that block direct connections): TURN_URLS (comma-separated, e.g.
 * "turn:turn.example.com:3478?transport=udp,turns:turn.example.com:5349") + TURN_SECRET (coturn's static-auth-secret):
 * short-lived credentials per member. STUN_URLS overrides the public STUN server.
 */
import { createHmac } from 'crypto'
import type { Payload } from 'payload'
import type { Call } from '../payload-types'
import { broadcast, toUid } from './hub'
import { logChange } from './sync'
import { findPair, pmRoom } from './pm'
import { isObjectId, profilesFor } from './data'
import { takenHere } from './devices'
import { pushToMember } from './push'
import { ChatError, dictionary, needPoster, type Ctx } from './service'
import { gcallAdd, gcallJoin, groupHistory, hideFromHistory, inGroupCall, widen } from './group-calls'

type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')
const RING_MS = 45_000          // not answered → missed
const SDP_MAX = 20_000
const LIVE = ['ringing', 'accepted']
const STALE_RING_MS = RING_MS + 15_000
const STALE_CALL_MS = 4 * 3600e3   // an "accepted" call this old was never closed (crash): ended

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return ctx.viewer.uid
}

/** STUN / TURN servers for this member (TURN credentials valid 12 hours). */
export function iceServers(uid: string) {
  const stun = (process.env.STUN_URLS || 'stun:stun.l.google.com:19302').split(',').map((s) => s.trim()).filter(Boolean)
  const out: { urls: string[]; username?: string; credential?: string }[] = [{ urls: stun }]
  const turn = (process.env.TURN_URLS || '').split(',').map((s) => s.trim()).filter(Boolean), secret = process.env.TURN_SECRET || ''
  if (turn.length && secret) {
    const username = Math.floor(Date.now() / 1000 + 12 * 3600) + ':' + uid
    out.push({ urls: turn, username, credential: createHmac('sha1', secret).update(username).digest('base64') })
  }
  return out
}
export async function ice(ctx: Ctx) {
  return { iceServers: iceServers(needMember(ctx)) }
}

const sdpOf = (ctx: Ctx, v: unknown) => {
  const s = str(v, SDP_MAX + 1)
  if (!s || s.length > SDP_MAX || !s.startsWith('v=0')) throw new ChatError(ctx.t('calls.err.sdp'))
  return s
}

/** Calls left "live" by a crash or a lost timer: settle them before deciding someone is busy. */
export async function liveCalls(payload: Payload, uids: string[]) {
  const res = await payload.find({ collection: 'calls', where: { and: [{ status: { in: LIVE } }, { or: [{ caller: { in: uids } }, { callee: { in: uids } }] }] }, pagination: false, depth: 0, overrideAccess: true })
  const live: Call[] = []
  for (const c of res.docs as Call[]) {
    const age = Date.now() - Date.parse(c.updatedAt)
    if (c.status === 'ringing' && age > STALE_RING_MS) await close(payload, c, 'missed', null)
    else if (c.status === 'accepted' && age > STALE_CALL_MS) await close(payload, c, 'ended', null)
    else live.push(c)
  }
  return live
}

const timers = ((globalThis as unknown as { __ocCallTimers?: Map<string, ReturnType<typeof setTimeout>> }).__ocCallTimers ||= new Map())

/** Start a call. */
export async function callStart(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const me = needMember(ctx)
  const to = str(b.to, 40)
  const kind = b.kind === 'video' ? 'video' : 'voice'
  if (!isObjectId(to) || to === me) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const pair = await findPair(ctx.payload, me, to)
  if (!pair || pair.status !== 'accepted') throw new ChatError(ctx.t('calls.err.notContact'), 403)
  const sdp = sdpOf(ctx, b.sdp)
  const live = await liveCalls(ctx.payload, [me, to])
  if (live.some((c) => relId(c.caller) === me || relId(c.callee) === me)) throw new ChatError(ctx.t('calls.err.inCall'), 409)
  const grouped = await inGroupCall(ctx.payload, [me, to])   // (src/chat/group-calls.ts)
  if (grouped.has(me)) throw new ChatError(ctx.t('calls.err.inCall'), 409)
  const busy = live.length > 0 || grouped.has(to)   // the other person is in a call
  const call = (await ctx.payload.create({ collection: 'calls', overrideAccess: true, data: { caller: me, callee: to, kind, status: busy ? 'busy' : 'ringing', ...(busy ? { endedAt: new Date().toISOString() } : { offer: sdp, early: [] }), adds: b.adds === true ? [me] : [] } })) as Call
  const id = String(call.id)
  if (busy) {
    await callLine(ctx.payload, call, 'busy')
    return { id, status: 'busy', iceServers: iceServers(me) }
  }
  const name = (ctx.member?.displayName || '').slice(0, 40)
  broadcast({ type: 'call', id, from: me, kind, sdp, at: Date.now() }, toUid(to))
  void pushToMember(ctx.payload, to, { call: true, title: name, body: ctx.t(kind === 'video' ? 'calls.push.video' : 'calls.push.voice'), i18n: { key: kind === 'video' ? 'calls.push.video' : 'calls.push.voice', vars: {} }, tag: 'call:' + id, data: { kind: 'call', id, from: me, name, video: kind === 'video' ? '1' : '0' } })
  timers.set(id, setTimeout(() => { void timeout(ctx.payload, id) }, RING_MS))
  return { id, status: 'ringing', iceServers: iceServers(me) }
}

async function timeout(payload: Payload, id: string) {
  timers.delete(id)
  const c = (await payload.findByID({ collection: 'calls', id, depth: 0, overrideAccess: true, disableErrors: true })) as Call | null
  if (c?.status === 'ringing') await close(payload, c, 'missed', null)
}

async function loadCall(ctx: Ctx, id: unknown, me: string) {
  const cid = str(id, 40)
  const c = isObjectId(cid) ? ((await ctx.payload.findByID({ collection: 'calls', id: cid, depth: 0, overrideAccess: true, disableErrors: true })) as Call | null) : null
  if (!c || (relId(c.caller) !== me && relId(c.callee) !== me)) throw new ChatError(ctx.t('calls.err.gone'), 404)
  return { c, other: relId(c.caller) === me ? relId(c.callee) : relId(c.caller), isCaller: relId(c.caller) === me }
}

/** One call as it is now. While it rings, the callee also gets the caller's offer and early candidates (an app opened
 *  from the ringing push missed the live `call` event). */
export async function callGet(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, other, isCaller } = await loadCall(ctx, b.id, me)
  const live = c.status === 'ringing' && Date.now() - Date.parse(c.createdAt) < STALE_RING_MS
  return {
    call: { id: String(c.id), with: other, out: isCaller, kind: c.kind, status: c.status === 'ringing' && !live ? 'missed' : c.status, at: Date.parse(c.createdAt), duration: c.duration || 0 },
    ...(c.moved ? { moved: c.moved } : {}),
    ...(!isCaller && live ? { sdp: c.offer || null, candidates: Array.isArray(c.early) ? c.early : [] } : {}),
    iceServers: iceServers(me),
    profiles: await profilesFor(ctx.payload, [other]),
  }
}

/** The callee's phone is ringing. */
export async function callRing(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, other, isCaller } = await loadCall(ctx, b.id, me)
  if (!isCaller && c.status === 'ringing') broadcast({ type: 'callState', id: String(c.id), state: 'ringing' }, toUid(other))
  return {}
}

/** The callee picks up. */
export async function callAnswer(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, other, isCaller } = await loadCall(ctx, b.id, me)
  if (isCaller) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  if (c.status !== 'ringing') throw new ChatError(ctx.t('calls.err.gone'), 410)
  const sdp = sdpOf(ctx, b.sdp)
  const t = timers.get(String(c.id)); if (t) { clearTimeout(t); timers.delete(String(c.id)) }
  await ctx.payload.update({ collection: 'calls', id: c.id, overrideAccess: true, data: { status: 'accepted', answeredAt: new Date().toISOString(), offer: null, early: null, adds: [...appsOf(c), ...(b.adds === true ? [me] : [])] } })
  broadcast({ type: 'callAnswer', id: String(c.id), sdp }, toUid(other))
  await takenHere(ctx, me, String(c.id))
  return { iceServers: iceServers(me) }
}

/** Connection candidates, passed to the other phone (not stored). */
export async function callIce(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, other } = await loadCall(ctx, b.id, me)
  if (!LIVE.includes(c.status)) return {}
  const candidates = (Array.isArray(b.candidates) ? b.candidates : []).slice(0, 20).filter((x) => x && typeof x === 'object' && typeof (x as Body).candidate === 'string' && ((x as Body).candidate as string).length < 1000)
  if (!candidates.length) return {}
  broadcast({ type: 'callIce', id: String(c.id), candidates }, toUid(other))
  // the caller's candidates while it rings are kept too (the callee's app may not be open yet: call-get gives them)
  if (c.status === 'ringing' && relId(c.caller) === me) {
    const early = Array.isArray(c.early) ? (c.early as unknown[]) : []
    if (early.length < 50) await ctx.payload.update({ collection: 'calls', id: c.id, overrideAccess: true, data: { early: [...early, ...candidates].slice(0, 50) } })
  }
  return {}
}

/** A new offer / answer during the call (video turned on or off, network changed). */
export async function callUpdate(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, other } = await loadCall(ctx, b.id, me)
  if (c.status !== 'accepted') throw new ChatError(ctx.t('calls.err.gone'), 410)
  const sdp = sdpOf(ctx, b.sdp)
  const sdpType = b.sdpType === 'answer' ? 'answer' : 'offer'
  const kind = b.kind === 'video' ? 'video' : b.kind === 'voice' ? 'voice' : undefined
  if (kind && kind !== c.kind) await ctx.payload.update({ collection: 'calls', id: c.id, overrideAccess: true, data: { kind } })
  broadcast({ type: 'callSdp', id: String(c.id), sdp, sdpType, ...(kind ? { kind } : {}) }, toUid(other))
  return {}
}

/** whose app can go from this call to one of several people */
const appsOf = (c: Call) => (Array.isArray(c.adds) ? (c.adds as string[]) : [])

/** `call-add` {id, uids, cam?, mic?}: more people into our call. What it answers is my place in the new one. */
export async function callAdd(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const { payload } = ctx, me = needMember(ctx)
  const { c, other } = await loadCall(ctx, b.id, me)
  // (they added someone at the same moment: into that call, and mine ring there too)
  if (c.moved) {
    const mine = await gcallJoin(ctx, { id: c.moved, video: b.cam === true })
    return { ...mine, ...(await gcallAdd(ctx, { id: c.moved, sid: mine.sid, uids: b.uids })) }
  }
  if (c.status !== 'accepted' || !c.answeredAt) throw new ChatError(ctx.t('calls.err.gone'), 410)
  if (!appsOf(c).includes(other)) {
    const them = (await profilesFor(payload, [other]))[other]
    throw new ChatError(ctx.t('gcall.err.oldApp', { name: them?.name || '' }), 409)
  }
  const end = new Date(), since = new Date(c.answeredAt)
  const duration = Math.max(0, Math.round((end.getTime() - since.getTime()) / 1000)), id = String(c.id)
  return widen(ctx, b, {
    other, starter: relId(c.caller), kind: c.kind, since,
    claim: async (to) => {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const r = await (payload.db as any).collections.calls.updateOne({ _id: id, status: 'accepted' }, { $set: { status: 'ended', endedAt: end, duration, moved: to } })
      if (!r.modifiedCount) return false
      broadcast({ type: 'callMoved', id, to }, toUid(other))
      await callLine(payload, { ...c, duration }, 'ended')
      for (const uid of [me, other]) await logChange(payload, 'u:' + uid, 'calls', id)
      return true
    },
  })
}

/** Hang up / decline / cancel. */
export async function callEnd(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const { c, isCaller } = await loadCall(ctx, b.id, me)
  if (!LIVE.includes(c.status)) return { status: c.status, duration: c.duration || 0 }
  const reason = str(b.reason, 20)
  // answered on one of my devices: another one whose ring just stopped (or that is in a call) doesn't end it
  if (!isCaller && c.status === 'accepted' && (reason === 'decline' || reason === 'busy')) return { status: c.status, duration: 0 }
  const status = reason === 'failed' ? 'failed'
    : c.status === 'accepted' ? 'ended'
    : isCaller ? 'cancelled'
    : reason === 'busy' ? 'busy' : 'declined'
  const done = await close(ctx.payload, c, status, me)
  return { status, duration: done.duration || 0 }
}

/** End a call: record it, tell both phones, leave a line in their private chat (and a missed-call note). */
async function close(payload: Payload, c: Call, status: string, by: string | null) {
  const id = String(c.id)
  const t = timers.get(id); if (t) { clearTimeout(t); timers.delete(id) }
  const end = new Date()
  const duration = status === 'ended' && c.answeredAt ? Math.max(0, Math.round((end.getTime() - Date.parse(c.answeredAt)) / 1000)) : 0
  const upd = (await payload.update({ collection: 'calls', id, overrideAccess: true, data: { status: status as Call['status'], endedAt: end.toISOString(), duration, offer: null, early: null, ...(by ? { endedBy: by } : {}) } })) as Call
  const caller = relId(c.caller), callee = relId(c.callee)
  broadcast({ type: 'callEnd', id, status, duration, by }, { uids: [caller, callee] })
  await callLine(payload, upd, status)
  if (status === 'missed' || status === 'cancelled') {
    const m = await payload.findByID({ collection: 'members', id: caller, depth: 0, overrideAccess: true, disableErrors: true, select: { displayName: true } })
    const d = await dictionary(payload, 'en')   // (one text for now: the app words it itself from data.kind)
    void pushToMember(payload, callee, { title: String(m?.displayName || ''), body: d[c.kind === 'video' ? 'calls.push.missedVideo' : 'calls.push.missedVoice'] || 'Missed call', tag: 'call:' + id, data: { kind: 'missedCall', id, from: caller, room: 'pm:' + caller } })
  }
  await logChange(payload, 'u:' + caller, 'calls', id)
  await logChange(payload, 'u:' + callee, 'calls', id)
  return upd
}

/** The line in the private chat: "Voice call · 3:12", "Missed video call"… (the app words it from `call`). */
async function callLine(payload: Payload, c: Call, status: string) {
  const caller = relId(c.caller), callee = relId(c.callee)
  await payload.create({
    collection: 'chat-messages', overrideAccess: true,
    data: { room: pmRoom(caller, callee), author: caller, text: '', call: { id: String(c.id), kind: c.kind, status, ...(c.duration ? { duration: c.duration } : {}) } },
  })
}

/** My call history (50 a page, newest first; `before`: ms of the oldest one I have). */
export async function calls(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const before = Number(b.before) || 0
  const res = await ctx.payload.find({
    collection: 'calls', sort: '-createdAt', limit: 50, depth: 0, overrideAccess: true,
    where: { and: [{ or: [{ caller: { equals: me } }, { callee: { equals: me } }] }, ...(before ? [{ createdAt: { less_than: new Date(before).toISOString() } }] : [])] },
  })
  // (one that went on with more people is in the list as that call)
  const list = (res.docs as Call[]).filter((c) => !c.moved)
    .filter((c) => !(Array.isArray(c.hiddenFor) && (c.hiddenFor as string[]).includes(me)))
    .map((c) => {
      const out = relId(c.caller) === me
      // what this person sees: a call they didn't answer is "missed" whatever the caller did
      const status = !out && (c.status === 'cancelled' || c.status === 'busy') ? 'missed' : c.status
      return { id: String(c.id), with: out ? relId(c.callee) : relId(c.caller), out, kind: c.kind, status, at: Date.parse(c.createdAt), duration: c.duration || 0 }
    })
  // group calls of the same stretch of time (all of what is left, on the last page)
  const last = res.docs[res.docs.length - 1] as Call | undefined
  const groups = await groupHistory(ctx.payload, me, before, res.hasNextPage && last ? Date.parse(last.createdAt) : 0, 200)
  return { calls: list, groups, more: res.hasNextPage, profiles: await profilesFor(ctx.payload, [...list.map((c) => c.with), ...groups.flatMap((c) => [c.by, ...(c.invited || [])])]) }
}

/** Remove calls from my history (the other person keeps theirs). */
export async function callsDelete(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const ids = (Array.isArray(b.ids) ? b.ids : []).map((x) => str(x, 40)).filter(isObjectId).slice(0, 100)
  if (!ids.length) return { removed: 0 }
  const res = await ctx.payload.find({ collection: 'calls', where: { and: [{ id: { in: ids } }, { or: [{ caller: { equals: me } }, { callee: { equals: me } }] }] }, pagination: false, depth: 0, overrideAccess: true })
  for (const c of res.docs as Call[]) {
    const hidden = Array.isArray(c.hiddenFor) ? (c.hiddenFor as string[]) : []
    if (!hidden.includes(me)) await ctx.payload.update({ collection: 'calls', id: c.id, overrideAccess: true, data: { hiddenFor: [...hidden, me] } })
  }
  return { removed: res.docs.length + (await hideFromHistory(ctx.payload, me, ids)) }
}
