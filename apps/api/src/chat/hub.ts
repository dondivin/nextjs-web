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
import type { WireMsg } from './data'
import { clusterOn, onCluster, publish, sharedGet, sharedSet, startCluster } from './cluster'

export type ViewerKind = 'anon' | 'member' | 'staff'
export type Viewer = { kind: ViewerKind; uid: string | null }
export type Presence = { room: string | null; typing: boolean }
export type ChatEvent = { type: string; [k: string]: unknown }
export type Client = { id: string; viewer: Viewer; presence: Presence; send: (e: ChatEvent) => void; seen?: number; close?: () => void }
export type Peer = { c: string; by: string | null; presence: Presence & { uid: string | null } }
/** Who receives an event: anyone matching one of these. No audience = everyone. */
export type Audience = { all?: boolean; staff?: boolean; signedIn?: boolean; uids?: string[] }

type Batch = { id: string; room: string; n: number; at: number }
type Hub = {
  clients: Map<string, Client>
  peersTimer: ReturnType<typeof setTimeout> | null
  lastPost: Map<string, number> // uid → time of the last message (slow mode)
  batches?: Map<string, Batch> // uid → photos being sent together (one album)
  remote?: Map<string, { at: number; peers: Map<string, Peer> }> // the other processes' connections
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
  const uids = new Set(a.uids || [])
  return (c: Client) => (!!a.staff && c.viewer.kind === 'staff') || (!!c.viewer.uid && (!!a.signedIn || uids.has(c.viewer.uid)))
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

/** A message that each client receives in the version it may see (lockWire). group: its id and members, for a group's message. */
export type MsgJob = { base: Record<string, unknown>; m: WireMsg; policy: MediaPolicy; to?: Audience; group?: { id: string; members: string[] } }
function deliverMsg({ base, m, policy, to, group }: MsgJob) {
  const ok = matcher(to), members = new Set(group?.members || []), inGroup = new Set(group ? [group.id] : []), none = new Set<string>()
  const variants = new Map<string, WireMsg>()
  for (const c of hub.clients.values()) {
    if (!ok(c)) continue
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
const asPeer = (c: Client): Peer => ({ c: c.id, by: c.viewer.uid, presence: { room: c.presence.room, typing: c.presence.typing, uid: c.viewer.uid } })
const localPeers = () => [...hub.clients.values()].map(asPeer)
export function peersList(): Peer[] {
  return [...localPeers(), ...[...remote.values()].flatMap((r) => [...r.peers.values()])]
}
export const onlineUids = () => new Set(peersList().map((p) => p.by).filter((x): x is string => !!x))

/** What changed since `known` (which is brought up to date). */
function diff(list: Peer[], known: Map<string, string>) {
  const set: Peer[] = [], ids = new Set<string>()
  for (const p of list) {
    ids.add(p.c)
    const j = JSON.stringify(p)
    if (known.get(p.c) !== j) { known.set(p.c, j); set.push(p) }
  }
  const del = [...known.keys()].filter((id) => !ids.has(id))
  del.forEach((id) => known.delete(id))
  return set.length || del.length ? { set, del } : null
}

/** Presence changes are batched (250 ms, up to 2 s when busy) and only the changes are sent, not the whole list. */
export function schedulePeers() {
  if (hub.peersTimer) return
  hub.peersTimer = setTimeout(() => {
    hub.peersTimer = null
    if (clusterOn()) { const d = diff(localPeers(), sharedPeers); if (d) publish('peers', d) }
    const d = diff(peersList(), sentPeers)
    if (d) deliver({ type: 'peersDelta', ...d })
  }, Math.min(2000, 250 + hub.clients.size))
}

const shareAll = () => publish('peersAll', localPeers())
onCluster<{ set: Peer[]; del: string[] }>('peers', ({ set, del }, from) => {
  const r = remote.get(from)
  if (!r) { publish('peersAsk', null); return }   // first news of that process: ask for its full list
  r.at = Date.now()
  set.forEach((p) => r.peers.set(p.c, p)); del.forEach((id) => r.peers.delete(id))
  schedulePeers()
})
onCluster<Peer[]>('peersAll', (list, from) => {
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
