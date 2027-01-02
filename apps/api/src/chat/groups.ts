import { leaveAll } from './group-calls'
import type { Payload, PayloadRequest } from 'payload'
import { isObjectId } from './data'
import type { Viewer } from './hub'
import { answersOf, badgesFor, hasAnswered, questionsOf, type Answers, type Question } from './questions'
import { roomWords } from './words'

/*
 * Groups & channels (created by the team). Stored message room: 'g:<roomId>'.
 * Who sees what:
 *   open    → everyone sees and reads it; members (one tap to join) post
 *   request → everyone sees name + description; members read and post; others can ask to join
 *   invite  → only members and invited people see it at all
 *   channel → only the team posts (members read and react); the team can do everything everywhere
 * A group may also leave the writing to its admins (`postPolicy` admins: announcements; the others read and react, and stay
 * in its calls), and its links to everyone (`linkPolicy` everyone; else its admins only).
 */
export type GroupStatus = 'member' | 'requested' | 'invited' | 'none'
export type GroupView = {
  id: string; name: string; description: string; rules: string; kind: 'group' | 'channel'; join: 'open' | 'request' | 'invite'
  gradient: string | null; members: number; requests?: number; status: GroupStatus; canRead: boolean; canPost: boolean
  isAdmin: boolean; isOwner: boolean; owned: boolean // owned = made by a member (not the team)
  media: { view: string; save: boolean }   // who sees pictures / voice messages here, saving allowed
  vis: 'public' | 'members' | 'hidden'; preview: boolean   // who sees it · non-members read before joining
  photo: string | null   // the room's picture (else its colours)
  forward: boolean   // its messages can be forwarded
  contact: boolean   // members can open each other's profile and message each other from the group
  post: 'everyone' | 'admins'   // who writes (a channel: its admins)
  links: 'everyone' | 'admins'   // who sends web links
  timer?: number   // disappearing messages: new ones go after this many seconds
  e2ee: boolean   // end-to-end encrypted: send only sealed messages (src/chat/e2ee.ts)
  since?: number   // encrypted, and I am a member: when I joined (nothing from before was sealed for me)
  questions: Question[]   // asked when joining (src/chat/questions.ts)
  answered: boolean   // the viewer answered the required ones (false only for a member who still has to: can't post yet)
  myAnswers?: Answers   // the viewer's own answers (members / people who asked to join)
  invitedBy?: string   // invited: who invites me
  badges?: Record<string, string[]>   // member id → the badges this viewer sees (answers of badge questions)
  bannedWords?: string[]   // the room's own blocked words (admins only: they edit them)
}

export const groupRoom = (id: string) => 'g:' + id
export const groupIdOf = (room: string) => (room.startsWith('g:') && isObjectId(room.slice(2)) ? room.slice(2) : null)
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

/**
 * Who sees a room and whether non-members can read it. Rooms made before these settings existed keep their old behaviour
 * (from "join": invite → hidden, else everyone; reading before joining only for open rooms).
 */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function roomVisibility(room: any): { vis: 'public' | 'members' | 'hidden'; preview: boolean } {
  const vis = room.visibility === 'public' || room.visibility === 'members' || room.visibility === 'hidden' ? room.visibility : room.join === 'invite' ? 'hidden' : 'public'
  const preview = typeof room.preview === 'boolean' ? room.preview : room.join === 'open'
  return { vis, preview }
}

/** who writes in a room, who sends links in it (a channel: always its admins; not set: everyone writes, admins send links) */
type Policies = { kind?: string | null; postPolicy?: string | null; linkPolicy?: string | null }
export const postsBy = (room: Policies) => (room.kind === 'channel' || room.postPolicy === 'admins' ? 'admins' : 'everyone')
export const linksBy = (room: Policies) => (room.kind !== 'channel' && room.linkPolicy === 'everyone' ? 'everyone' : 'admins')
/** may this person send a link there? */
export const mayLink = (acc: { room: Policies; isAdmin: boolean }) => acc.isAdmin || linksBy(acc.room) === 'everyone'

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function rules(room: any, viewer: Viewer, status: GroupStatus, admin: boolean, answered = true) {
  const staff = viewer.kind === 'staff'
  // a member who made the room, or — for a room made by the team — the team account that made it
  const isOwner = !!viewer.uid && (room.owner ? relId(room.owner) === viewer.uid : staff && relId(room.createdBy) === viewer.uid)
  const isAdmin = staff || isOwner || (status === 'member' && admin)   // admins manage the room and post in a channel
  const { vis, preview } = roomVisibility(room)
  const pending = status === 'invited' || status === 'requested'
  // sees it without being a member: everyone (public), signed-in accounts (members), or because they were invited / asked
  const seesAsGuest = vis === 'public' || (vis === 'members' && !!viewer.uid) || pending
  return {
    visible: staff || isOwner || status === 'member' || seesAsGuest,
    canRead: staff || isOwner || status === 'member' || (seesAsGuest && preview),
    // a member who hasn't answered the required questions reads but doesn't post (admins never have to answer)
    canPost: staff || isOwner || (status === 'member' && (admin || (postsBy(room) === 'everyone' && answered))),
    isAdmin, isOwner,
  }
}

/** Every active room this viewer can see, with their membership and what they may do. */
export async function roomsFor(payload: Payload, viewer: Viewer, req?: PayloadRequest): Promise<GroupView[]> {
  const rooms = await payload.find({ collection: 'chat-rooms', where: { active: { equals: true } }, sort: 'order', pagination: false, depth: 0, overrideAccess: true, req })
  if (!rooms.docs.length) return []
  const ids = rooms.docs.map((r) => String(r.id))
  const all = await payload.find({ collection: 'chat-room-members', where: { room: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { room: true, member: true, status: true, admin: true, answers: true, joinedAt: true, createdAt: true, invitedBy: true }, req })
  const since: Record<string, number> = {}
  const count: Record<string, number> = {}, requests: Record<string, number> = {}, mine: Record<string, GroupStatus> = {}, adm: Record<string, boolean> = {}, myAns: Record<string, Answers> = {}, inviter: Record<string, string> = {}
  const answersIn: Record<string, { uid: string; a: Answers }[]> = {}   // members' answers per room (for badges)
  for (const m of all.docs) {
    const r = relId(m.room)
    if (m.status === 'member') { count[r] = (count[r] || 0) + 1; if (m.answers) (answersIn[r] = answersIn[r] || []).push({ uid: relId(m.member), a: answersOf(m) }) }
    if (m.status === 'requested') requests[r] = (requests[r] || 0) + 1
    if (viewer.uid && relId(m.member) === viewer.uid) { mine[r] = m.status as GroupStatus; adm[r] = !!m.admin; myAns[r] = answersOf(m); if (m.status === 'invited' && m.invitedBy) inviter[r] = m.invitedBy; if (m.status === 'member') since[r] = Date.parse(m.joinedAt || m.createdAt) || 0 }
  }
  // room pictures: one look-up for all of them
  const photoIds = rooms.docs.map((r) => relId(r.photo)).filter(Boolean)
  const photos: Record<string, string> = {}
  if (photoIds.length) for (const m of (await payload.find({ collection: 'media', where: { id: { in: photoIds } }, pagination: false, depth: 0, overrideAccess: true, select: { url: true, filename: true }, req })).docs) if (m.url) photos[String(m.id)] = m.url   // (the url is computed from the file name)
  const out: GroupView[] = []
  for (const r of rooms.docs) {
    const id = String(r.id), status = mine[id] || 'none', qs = questionsOf(r), answered = hasAnswered(qs, myAns[id] || {})
    const can = rules(r, viewer, status, !!adm[id], answered)
    if (!can.visible) continue
    // badges: answers of badge questions, as this viewer may see them (only for people who can read the room)
    let badges: Record<string, string[]> | undefined
    if (can.canRead && qs.some((q) => q.badge === 'everyone' || (q.badge === 'admins' && can.isAdmin))) {
      badges = {}
      for (const x of answersIn[id] || []) { const b = badgesFor(qs, x.a, can.isAdmin); if (b.length) badges[x.uid] = b }
    }
    out.push({
      id, name: r.name, description: r.description || '', rules: r.rules || '', kind: (r.kind || 'group') as GroupView['kind'], join: (r.join || 'open') as GroupView['join'],
      // a room made by the team (no member owner): its creator is part of it, though not stored as a membership
      gradient: r.gradient || null, members: (count[id] || 0) + (teamCreatorOf(r) ? 1 : 0), ...(can.isAdmin ? { requests: requests[id] || 0 } : {}),
      status, canRead: can.canRead, canPost: can.canPost, isAdmin: can.isAdmin, isOwner: can.isOwner, owned: !!r.owner,
      media: { view: r.mediaView || 'everyone', save: r.mediaSave !== false },
      ...roomVisibility(r),
      photo: photos[relId(r.photo)] || null,
      forward: r.allowForward !== false,
      contact: r.memberContact === true,
      post: postsBy(r), links: linksBy(r),
      ...(r.timer ? { timer: Number(r.timer) } : {}),
      e2ee: !!r.e2ee,
      ...(r.e2ee && since[id] ? { since: since[id] } : {}),
      questions: qs, answered: status !== 'member' || !!adm[id] || answered,   // (admins never have to answer)
      ...(status === 'member' || status === 'requested' ? { myAnswers: myAns[id] || {} } : {}),
      ...(inviter[id] ? { invitedBy: inviter[id] } : {}),
      ...(badges ? { badges } : {}),
      ...(can.isAdmin ? { bannedWords: roomWords(r) } : {}),
    })
  }
  return out
}

/** One room as seen by one viewer (null when it doesn't exist / is archived / is invisible to them). */
export async function roomAccess(payload: Payload, viewer: Viewer, roomId: string) {
  if (!isObjectId(roomId)) return null
  const room = await payload.findByID({ collection: 'chat-rooms', id: roomId, depth: 0, overrideAccess: true, disableErrors: true })
  if (!room || !room.active) return null
  let status: GroupStatus = 'none', admin = false, answers: Answers = {}
  if (viewer.kind === 'member' && viewer.uid) {
    const m = await payload.find({ collection: 'chat-room-members', where: { key: { equals: `${roomId}_${viewer.uid}` } }, limit: 1, depth: 0, overrideAccess: true })
    status = (m.docs[0]?.status as GroupStatus) || 'none'
    admin = !!m.docs[0]?.admin
    answers = answersOf(m.docs[0])
  }
  const questions = questionsOf(room)
  const can = rules(room, viewer, status, admin, hasAnswered(questions, answers))
  return can.visible ? { room, status, questions, answers, ...can } : null
}

/** The team account that made a room with no member owner (it takes part like a member, without a membership row). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const teamCreatorOf = (room: any): string | null => (!room.owner && room.createdBy ? relId(room.createdBy) || null : null)

/** How many people are in a room, its team creator included (what someone reads before joining: never who they are). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function roomSize(payload: Payload, room: any): Promise<number> {
  const n = await payload.count({ collection: 'chat-room-members', where: { and: [{ room: { equals: String(room.id) } }, { status: { equals: 'member' } }] }, overrideAccess: true })
  return n.totalDocs + (teamCreatorOf(room) ? 1 : 0)
}

/** Everyone taking part in a room: its members + the team creator of a team-made room (for read receipts). */
export async function participantUids(payload: Payload, roomId: string, req?: PayloadRequest) {
  const [uids, room] = await Promise.all([
    memberUids(payload, roomId, req),
    payload.findByID({ collection: 'chat-rooms', id: roomId, depth: 0, overrideAccess: true, disableErrors: true, select: { owner: true, createdBy: true }, req }),
  ])
  const creator = room ? teamCreatorOf(room) : null
  return creator && !uids.includes(creator) ? [...uids, creator] : uids
}

/** Who runs a room: its admins and its owner. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function adminUids(payload: Payload, room: any, req?: PayloadRequest) {
  const res = await payload.find({ collection: 'chat-room-members', where: { and: [{ room: { equals: String(room.id) } }, { status: { equals: 'member' } }, { admin: { equals: true } }] }, pagination: false, depth: 0, overrideAccess: true, select: { member: true }, req })
  return [...res.docs.map((d) => relId(d.member)), ...(room.owner ? [relId(room.owner)] : [])]
}

/** Member ids of a room (status member). */
export async function memberUids(payload: Payload, roomId: string, req?: PayloadRequest) {
  const res = await payload.find({ collection: 'chat-room-members', where: { and: [{ room: { equals: roomId } }, { status: { equals: 'member' } }] }, pagination: false, depth: 0, overrideAccess: true, select: { member: true }, req })
  return res.docs.map((d) => relId(d.member))
}

/** The members of a room who may write in it (the same rule as `canPost`), for the Reply button of a notification. */
export async function posterUids(payload: Payload, roomId: string): Promise<Set<string>> {
  const [room, res] = await Promise.all([
    payload.findByID({ collection: 'chat-rooms', id: roomId, depth: 0, overrideAccess: true, disableErrors: true }),
    payload.find({ collection: 'chat-room-members', where: { and: [{ room: { equals: roomId } }, { status: { equals: 'member' } }] }, pagination: false, depth: 0, overrideAccess: true, select: { member: true, admin: true, answers: true } }),
  ])
  if (!room || !room.active) return new Set()
  const questions = questionsOf(room)
  return new Set(res.docs.filter((d) => rules(room, { kind: 'member', uid: relId(d.member) } as Viewer, 'member', !!d.admin, hasAnswered(questions, answersOf(d))).canPost).map((d) => relId(d.member)))
}

/**
 * Sets (or removes, with null / 'none') a membership. `answers`: the member's answers to the room's questions, stored with it.
 * `invitedBy`: who invites them (kept, for the line when they join). Gives what they were before, and who had invited them.
 */
export async function setMembership(payload: Payload, roomId: string, memberId: string, status: GroupStatus | null, answers?: Answers, invitedBy?: string): Promise<{ was: GroupStatus; invitedBy: string | null }> {
  const key = `${roomId}_${memberId}`
  const found = await payload.find({ collection: 'chat-room-members', where: { key: { equals: key } }, limit: 1, depth: 0, overrideAccess: true })
  const doc = found.docs[0], before = { was: (doc?.status as GroupStatus) || 'none', invitedBy: doc?.invitedBy || null }
  if (!status || status === 'none') {
    if (doc) await payload.delete({ collection: 'chat-room-members', id: doc.id, overrideAccess: true })
    await leaveAll(payload, memberId, { room: roomId })   // out of the call that is on there
    return before
  }
  const extra = {
    ...(answers ? { answers } : {}),
    ...(invitedBy ? { invitedBy } : {}),
    ...(status === 'member' && doc?.status !== 'member' ? { joinedAt: new Date().toISOString() } : {}),
  }
  if (doc) { if (doc.status !== status || answers || invitedBy) await payload.update({ collection: 'chat-room-members', id: doc.id, data: { status, ...extra }, overrideAccess: true }); return before }
  await payload.create({ collection: 'chat-room-members', data: { key, room: roomId, member: memberId, status, ...extra }, overrideAccess: true })
  return before
}

export async function setRoomAdmin(payload: Payload, roomId: string, memberId: string, admin: boolean) {
  const found = await payload.find({ collection: 'chat-room-members', where: { key: { equals: `${roomId}_${memberId}` } }, limit: 1, depth: 0, overrideAccess: true })
  const doc = found.docs[0]
  if (!doc || doc.status !== 'member') return false
  if (!!doc.admin !== admin) await payload.update({ collection: 'chat-room-members', id: doc.id, data: { admin }, overrideAccess: true })
  return true
}
