import { seeEachOther } from './seen'
import type { Payload, PayloadRequest } from 'payload'
import { isObjectId } from './data'

/*
 * Member-to-member private chats (consent first). Stored room id: 'pm:<idA>_<idB>' (ids sorted).
 * The browser calls the same chat 'pm:<otherMemberId>'.
 */
export const pairKey = (a: string, b: string) => [a, b].sort().join('_')
export const pmRoom = (a: string, b: string) => 'pm:' + pairKey(a, b)
/** The two member ids of a 'pm:' room, or null. */
export function pmMembers(room: string): [string, string] | null {
  if (!room.startsWith('pm:')) return null
  const [a, b] = room.slice(3).split('_')
  return isObjectId(a) && isObjectId(b) ? [a, b] : null
}

/** How viewer `me` sees the relation with `other`. */
export type PmStatus = 'none' | 'pending-out' | 'pending-in' | 'accepted' | 'blocked'
export type PmRel = { uid: string; status: PmStatus; id?: string; note?: string; at?: number; lastSeen?: number; timer?: number }

const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function relView(doc: any, me: string): PmRel | null {
  const from = relId(doc.from), to = relId(doc.to)
  const other = from === me ? to : from
  const at = Date.parse(doc.updatedAt || doc.createdAt) || 0
  switch (doc.status) {
    case 'pending': return { uid: other, status: from === me ? 'pending-out' : 'pending-in', id: String(doc.id), note: from === me ? undefined : doc.note || undefined, at }
    case 'accepted': return { uid: other, status: 'accepted', id: String(doc.id), at, ...(doc.timer ? { timer: Number(doc.timer) } : {}) }
    // only the person who blocked sees it; the other side just sees nothing
    case 'blocked': return relId(doc.blockedBy) === me ? { uid: other, status: 'blocked', id: String(doc.id), at } : null
    default: return null // declined: invisible to both
  }
}

type Seen = { lastSeenAt?: string | null; seenPolicy?: string | null }
/** when `m` was last here, as `me` may know it (0: hidden or never) */
function lastSeenOf(m: Seen | undefined, me: Seen | undefined, status: PmStatus) {
  const pair = status === 'accepted' ? 'contact' : status === 'blocked' ? 'blocked' : null
  return m?.lastSeenAt && seeEachOther(m.seenPolicy, me?.seenPolicy, pair) ? Date.parse(m.lastSeenAt) : 0
}

/** the people a member has an open private chat with, and those blocked (either way) */
export async function pairsOf(payload: Payload, me: string) {
  const res = await payload.find({ collection: 'chat-requests', where: { and: [{ or: [{ from: { equals: me } }, { to: { equals: me } }] }, { status: { in: ['accepted', 'blocked'] } }] }, pagination: false, depth: 0, overrideAccess: true, select: { from: true, to: true, status: true } })
  const contacts = new Set<string>(), blocked = new Set<string>()
  for (const d of res.docs) {
    const other = relId(d.from) === me ? relId(d.to) : relId(d.from)
    if (other) (d.status === 'accepted' ? contacts : blocked).add(other)
  }
  return { contacts, blocked }
}

/** each open private chat of `me`, as both of them see it now (of: whose view) */
export async function contactViews(payload: Payload, me: string) {
  const res = await payload.find({ collection: 'chat-requests', where: { and: [{ or: [{ from: { equals: me } }, { to: { equals: me } }] }, { status: { equals: 'accepted' } }] }, pagination: false, depth: 0, overrideAccess: true })
  return bothViews(payload, res.docs)
}

/** these private chats, each as its two members see it (of: whose view), with the other's last-seen time */
export async function bothViews(payload: Payload, docs: { from: unknown; to: unknown }[], req?: PayloadRequest) {
  const pairs = docs.map((d) => [relId(d.from), relId(d.to)])
  const ms = await payload.find({ collection: 'members', where: { id: { in: [...new Set(pairs.flat())] } }, pagination: false, depth: 0, overrideAccess: true, select: { lastSeenAt: true, seenPolicy: true }, req })
  const by = new Map(ms.docs.map((m) => [String(m.id), m]))
  return docs.flatMap((d, i) => [pairs[i], [...pairs[i]].reverse()].flatMap(([of, other]) => {
    const rel = relView(d, of)
    return rel ? [{ of, rel: { ...rel, lastSeen: lastSeenOf(by.get(other), by.get(of), rel.status) } }] : []
  }))
}

/** Every relation of a member (requests both ways, accepted chats, people they blocked) with the partner's last-seen time. */
export async function relationsOf(payload: Payload, me: string, req?: PayloadRequest): Promise<PmRel[]> {
  const res = await payload.find({
    collection: 'chat-requests',
    where: { or: [{ from: { equals: me } }, { to: { equals: me } }] },
    pagination: false,
    depth: 0,
    overrideAccess: true,
    req,
  })
  const rels = res.docs.map((d) => relView(d, me)).filter((r): r is PmRel => !!r)
  const ids = rels.map((r) => r.uid)
  if (ids.length) {
    ids.push(me)   // (my own choice counts too)
    const ms = await payload.find({ collection: 'members', where: { id: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { lastSeenAt: true, seenPolicy: true }, req })
    const seen = new Map(ms.docs.map((m) => [String(m.id), m]))
    for (const r of rels) r.lastSeen = lastSeenOf(seen.get(r.uid), seen.get(me), r.status)
  }
  return rels
}

export async function findPair(payload: Payload, a: string, b: string) {
  const res = await payload.find({ collection: 'chat-requests', where: { pairKey: { equals: pairKey(a, b) } }, limit: 1, depth: 0, overrideAccess: true })
  return res.docs[0] || null
}
