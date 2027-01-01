/**
 * Realtime hub for the site chat.
 * Every open chat stream (SSE connection, one per browser tab) is a client here. Payload hooks and the chat API
 * publish events through this hub; it keeps the presence list (who is online, in which room, typing).
 *
 * State lives on globalThis so every Next.js route bundle and the Payload hooks share the same instance.
 * One process: everything stays in memory. Several (REDIS_URL set, see cluster.ts): each process keeps its own
 * connections; events and presence reach the others through Redis. That is why audiences are plain data, not functions.
 */
import type { MediaPolicy } from './media-policy'
import { lockWire } from './media-lock'
import { seesLine } from './line-rules'
import type { WireMsg } from './data'
import { seeEachOther, type Privacy, type SeenPolicy } from './seen'
import { clusterOn, onCluster, publish, sharedGet, sharedSet, startCluster } from './cluster'

export type ViewerKind = 'anon' | 'member' | 'staff'
export type Viewer = { kind: ViewerKind; uid: string | null }
export type Presence = { room: string | null; typing: boolean }
export type ChatEvent = { type: string; [k: string]: unknown }
export type Client = { id: string; viewer: Viewer; presence: Presence; send: (e: ChatEvent) => void; seen?: number; close?: () => void; privacy?: Privacy; sid?: string }
export type Peer = { c: string; by: string | null; presence: Presence & { uid: string | null } }
/** as the processes know it: with who may see this person (never sent to a phone) */
type Held = Peer & { seen?: SeenPolicy }
/** Who receives an event: anyone matching one of these. No audience = everyone. */
export type Audience = { all?: boolean; staff?: boolean; signedIn?: boolean; uids?: string[]; /** one device's sign-in (member-devices.sid) */ sids?: string[] }

type Batch = { id: string; room: string; n: number; at: number }
type Hub = {
  clients: Map<string, Client>
  peersTimer: ReturnType<typeof setTimeout> | null
  lastPost: Map<string, number> // uid → time of the last message (slow mode)
  batches?: Map<string, Batch> // uid → photos being sent together (one album)
  remote?: Map<string, { at: number; peers: Map<string, Held> }> // the other processes' connections
  sentPeers?: Map<string, string> // what our clients were last told
  sharedPeers?: Map<string, string> // what the other processes were last told
}

const g = globalThis as unknown as { __ocChatHub?: Hub }
export const hub: Hub = g.__ocChatHub || (g.__ocChatHub = { clients: new Map(), peersTimer: null, lastPost: new Map() })
const remote = (hub.remote ||= new Map())
const sentPeers = (hub.sentPeers ||= new Map())
const sharedPeers = (hub.sharedPeers ||= new Map())

/** Nobody to tell, here or in another process. */
export const nobodyListening = () => hub.clients.size === 0 && !clusterOn()

function matcher(a?: Audience) {
  if (!a || a.all) return () => true
  const uids = new Set(a.uids || []), sids = new Set(a.sids || [])
  return (c: Client) => (!!a.staff && c.viewer.kind === 'staff') || (!!c.viewer.uid && (!!a.signedIn || uids.has(c.viewer.uid))) || (!!c.sid && sids.has(c.sid))
}
export const toStaff: Audience = { staff: true }
export const toUid = (uid: string): Audience => ({ uids: [uid] })

/* ---------- events ---------- */
function deliver(event: ChatEvent, to?: Audience) {
  const ok = matcher(to)
  for (const c of hub.clients.values()) if (ok(c)) { try { c.send(event) } catch { /* closed */ } }
}
export function broadcast(event: ChatEvent, to?: Audience) {
  deliver(event, to)
  publish('event', { event, to })
}
onCluster<{ event: ChatEvent; to?: Audience }>('event', ({ event, to }) => deliver(event, to))

/** A message that each client receives in the version it may see (lockWire). group: its id, members and (for a line about the room) admins. */
export type MsgJob = { base: Record<string, unknown>; m: WireMsg; policy: MediaPolicy; to?: Audience; group?: { id: string; members: string[]; admins?: string[] } }
function deliverMsg({ base, m, policy, to, group }: MsgJob) {
  const ok = matcher(to), members = new Set(group?.members || []), inGroup = new Set(group ? [group.id] : []), none = new Set<string>(), admins = new Set(group?.admins || [])
  const variants = new Map<string, WireMsg>()
  for (const c of hub.clients.values()) {
    if (!ok(c)) continue
    const me = c.viewer.uid || ''
    if (!seesLine(m, c.viewer, policy, () => ({ member: members.has(me), admin: admins.has(me) }))) continue
    const w = lockWire(m, c.viewer, policy, c.viewer.uid && members.has(c.viewer.uid) ? inGroup : none)
    const key = JSON.stringify([w.locked, w.nosave, !!w.image, !!w.voice, !!w.video, !!w.doc, !!w.reply?.thumb])
    if (!variants.has(key)) variants.set(key, w)
    try { c.send({ ...base, type: 'msg', m: variants.get(key) }) } catch { /* closed */ }
  }
}
export function broadcastMsg(job: MsgJob) {
  deliverMsg(job)
  publish('msg', job)
}
onCluster<MsgJob>('msg', deliverMsg)

/* ---------- presence ---------- */
const asPeer = (c: Client): Held => ({ c: c.id, by: c.viewer.uid, presence: { room: c.presence.room, typing: c.presence.typing, uid: c.viewer.uid }, ...(c.privacy && c.privacy.seen !== 'everyone' ? { seen: c.privacy.seen } : {}) })
const asSent = ({ c, by, presence }: Held): Peer => ({ c, by, presence })
const localPeers = () => [...hub.clients.values()].map(asPeer)
/** everyone connected (for the server's own use: `peersFor` is what a phone may know) */
export function peersList(): Held[] {
  return [...localPeers(), ...[...remote.values()].flatMap((r) => [...r.peers.values()])]
}
export const onlineUids = () => new Set(peersList().map((p) => p.by).filter((x): x is string => !!x))

/** may this connection know that `p` is online? (src/chat/privacy.ts) */
function sees(c: Client, p: Held) {
  if (!p.by || p.by === c.viewer.uid || c.viewer.kind === 'staff') return true
  return seeEachOther(p.seen, c.privacy?.seen, c.privacy?.blocked.has(p.by) ? 'blocked' : c.privacy?.contacts.has(p.by) ? 'contact' : null)
}
/** who is online, as the connection `id` may see it */
export function peersFor(id: string): Peer[] {
  const c = hub.clients.get(id)
  return c ? peersList().filter((p) => sees(c, p)).map(asSent) : []
}

/** What changed since `known` (which is brought up to date). gone: as they were; moved: who changed who may see them. */
function diff(list: Held[], known: Map<string, string>) {
  const set: Held[] = [], ids = new Set<string>(), gone: Held[] = [], moved = new Set<string>()
  for (const p of list) {
    ids.add(p.c)
    const j = JSON.stringify(p)
    const had = known.get(p.c)
    if (had === j) continue
    if (had && (JSON.parse(had) as Held).seen !== p.seen) moved.add(p.c)
    known.set(p.c, j)
    set.push(p)
  }
  const del = [...known.keys()].filter((id) => !ids.has(id))
  for (const id of del) { gone.push(JSON.parse(known.get(id) as string) as Held); known.delete(id) }
  return set.length || del.length ? { set, del, gone, moved } : null
}

/** Presence changes are batched (250 ms, up to 2 s when busy) and only the changes are sent, not the whole list. */
export function schedulePeers() {
  if (hub.peersTimer) return
  hub.peersTimer = setTimeout(() => {
    hub.peersTimer = null
    if (clusterOn()) { const d = diff(localPeers(), sharedPeers); if (d) publish('peers', { set: d.set, del: d.del }) }
    const d = diff(peersList(), sentPeers)
    if (!d) return
    for (const c of hub.clients.values()) {
      const set: Peer[] = [], del = d.gone.filter((p) => sees(c, p)).map((p) => p.c)
      for (const p of d.set) { if (sees(c, p)) set.push(asSent(p)); else if (d.moved.has(p.c)) del.push(p.c) }
      if (set.length || del.length) { try { c.send({ type: 'peersDelta', set, del }) } catch { /* closed */ } }
    }
  }, Math.min(2000, 250 + hub.clients.size))
}

const shareAll = () => publish('peersAll', localPeers())
onCluster<{ set: Held[]; del: string[] }>('peers', ({ set, del }, from) => {
  const r = remote.get(from)
  if (!r) { publish('peersAsk', null); return }   // first news of that process: ask for its full list
  r.at = Date.now()
  set.forEach((p) => r.peers.set(p.c, p)); del.forEach((id) => r.peers.delete(id))
  schedulePeers()
})
onCluster<Held[]>('peersAll', (list, from) => {
  remote.set(from, { at: Date.now(), peers: new Map(list.map((p) => [p.c, p])) })
  schedulePeers()
})
onCluster('peersAsk', shareAll)
onCluster<{ again: boolean }>('connected', ({ again }) => {
  startSweep()
  // Redis was away: events may have been missed, so our tabs reconnect and load everything fresh
  if (again) for (const c of [...hub.clients.values()]) dropClient(c.id)
  shareAll()
  publish('peersAsk', null)
})

export function addClient(c: Client) {
  startCluster()
  c.seen = Date.now()
  hub.clients.set(c.id, c)
  schedulePeers()
  startSweep()
}

/*
 * Dead connections: a closed tab doesn't always tell the server (dev server, flaky networks), which left "ghost" people
 * online. Every open chat checks in at least once a minute (presence keep-alive); connections silent for 150 s are dropped.
 * Also here: each process repeats its list every 20 s, and a process silent for 60 s (stopped) is forgotten.
 */
const STALE_MS = 150_000
const g2 = globalThis as unknown as { __ocChatSweep?: ReturnType<typeof setInterval> }
function startSweep() {
  if (g2.__ocChatSweep) return
  g2.__ocChatSweep = setInterval(() => {
    const now = Date.now()
    for (const c of [...hub.clients.values()]) if (now - (c.seen || 0) > STALE_MS) dropClient(c.id)
    if (!clusterOn()) return
    for (const [id, r] of remote) if (now - r.at > 60_000) { remote.delete(id); schedulePeers() }
    shareAll()
  }, 20_000)
  g2.__ocChatSweep.unref?.()
}
export function dropClient(id: string) {
  const c = hub.clients.get(id)
  if (!c) return
  hub.clients.delete(id)
  try { c.close?.() } catch {}
  schedulePeers()
}
/** Close every connection of one account (deleted / banned). */
function dropLocal(uid: string) {
  for (const c of [...hub.clients.values()]) if (c.viewer.uid === uid) dropClient(c.id)
}
export function dropUid(uid: string) {
  dropLocal(uid)
  publish('dropUid', uid)
}
onCluster<string>('dropUid', dropLocal)

/** Close the connections of one device (signed out from the main phone); the account's others stay. */
function dropSidLocal(sid: string) {
  for (const c of [...hub.clients.values()]) if (c.sid === sid) dropClient(c.id)
}
export function dropSid(sid: string) {
  dropSidLocal(sid)
  publish('dropSid', sid)
}
onCluster<string>('dropSid', dropSidLocal)

/** A device got a new session while its stream is open (`session-renew`): what is meant for it, and signing it out, still
 *  find that stream. */
function moveSidLocal({ from, to }: { from: string; to: string }) {
  for (const c of hub.clients.values()) if (c.sid === from) c.sid = to
}
export function moveSid(from: string, to: string) {
  moveSidLocal({ from, to })
  publish('moveSid', { from, to })
}
onCluster<{ from: string; to: string }>('moveSid', moveSidLocal)

export function removeClient(id: string) {
  if (hub.clients.delete(id)) schedulePeers()
}

function setLocal(id: string, uid: string | null, p: Partial<Presence>) {
  const c = hub.clients.get(id)
  if (!c || c.viewer.uid !== uid) return false
  c.seen = Date.now()
  if (p.room !== undefined) c.presence.room = p.room
  if (p.typing !== undefined) c.presence.typing = p.typing
  schedulePeers()
  return true
}
export function setPresence(id: string, uid: string | null, p: Partial<Presence>) {
  if (hub.clients.has(id)) return setLocal(id, uid, p)
  publish('presence', { id, uid, p })   // the stream may be open in another process
  return clusterOn()
}
onCluster<{ id: string; uid: string | null; p: Partial<Presence> }>('presence', ({ id, uid, p }) => { setLocal(id, uid, p) })

/** Someone changed who sees them online, or a pair became contacts / blocked / nothing: their open phones are told anew. */
type PrivacyChange = { seen?: SeenPolicy; pair?: { uid: string; is: 'contact' | 'blocked' | null } }
function privacyLocal(uid: string, change: PrivacyChange) {
  for (const c of hub.clients.values()) {
    if (c.viewer.uid !== uid || !c.privacy) continue
    if (change.seen) c.privacy.seen = change.seen
    if (change.pair) {
      const { uid: other, is } = change.pair
      if (is === 'contact') c.privacy.contacts.add(other); else c.privacy.contacts.delete(other)
      if (is === 'blocked') c.privacy.blocked.add(other); else c.privacy.blocked.delete(other)
    }
    const all = change.pair ? peersList().filter((p) => p.by === change.pair?.uid) : peersList()
    const set = all.filter((p) => sees(c, p)).map(asSent), shown = new Set(set.map((p) => p.c))
    try { c.send({ type: 'peersDelta', set, del: all.map((p) => p.c).filter((id) => !shown.has(id)) }) } catch { /* closed */ }
  }
  schedulePeers()
}
export function setPrivacy(uid: string, change: PrivacyChange) {
  privacyLocal(uid, change)
  publish('privacy', { uid, change })
}
onCluster<{ uid: string; change: PrivacyChange }>('privacy', ({ uid, change }) => privacyLocal(uid, change))

/* ---------- slow mode and albums (shared between processes; this process's memory if Redis is away) ---------- */
export async function lastPostAt(uid: string) {
  return Math.max(hub.lastPost.get(uid) || 0, Number(await sharedGet('post:' + uid)) || 0)
}
export async function notePost(uid: string) {
  const now = Date.now()
  hub.lastPost.set(uid, now)
  await sharedSet('post:' + uid, String(now), 24 * 3600e3)
}
export async function albumOf(uid: string): Promise<Batch | undefined> {
  const s = await sharedGet('album:' + uid)
  if (s) { try { return JSON.parse(s) as Batch } catch {} }
  return hub.batches?.get(uid)
}
export async function noteAlbumPhoto(uid: string, id: string, room: string) {
  const cur = await albumOf(uid)
  const next = cur && cur.id === id && cur.room === room ? { ...cur, n: cur.n + 1 } : { id, room, n: 1, at: Date.now() }
  ;(hub.batches ||= new Map()).set(uid, next)
  await sharedSet('album:' + uid, JSON.stringify(next), 180_000)
}
