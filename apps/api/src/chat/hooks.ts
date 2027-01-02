import type { CollectionAfterChangeHook, CollectionAfterDeleteHook, Payload, PayloadRequest } from 'payload'
import type { ChatMessage } from '../payload-types'
import { broadcast, broadcastMsg, dropUid, nobodyListening, toStaff, toUid, setPrivacy } from './hub'
import { bothViews, pmMembers } from './pm'
import { adminUids, groupIdOf, memberUids, roomVisibility } from './groups'
import { mediaPolicy } from './media-policy'
import { activeMatches, clearChatCache, imagesFor, mutedMap, myReports, profilesFor, reportCounts, toWire } from './data'
import { logChange } from './sync'

/*
 * Payload hooks → live chat. Whatever changes a message, member, report or match (the chat API, the custom back office,
 * or the raw /cms editor) goes through these hooks, so every open chat updates without a reload.
 * Hooks never throw: a failed broadcast must not fail the database write.
 */

const relKey = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

/** Staff changed their chat name or avatar in the back office → update open chats. */
export const onStaffChange: CollectionAfterChangeHook = async ({ doc, previousDoc, req, operation }) => {
  if (nobodyListening() || operation !== 'update') return doc
  if (doc.name === previousDoc?.name && doc.chatGradient === previousDoc?.chatGradient && relKey(doc.chatAvatar) === relKey(previousDoc?.chatAvatar)) return doc
  try {
    broadcast({ type: 'profiles', profiles: await profilesFor(req.payload, [String(doc.id)], req) })
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] staff profile broadcast failed' })
  }
  return doc
}

export const onMessageChange: CollectionAfterChangeHook = async ({ doc, req, operation }) => {
  // the change log first: devices that are offline now catch up from it (sync)
  await logChange(req.payload, String(doc.room || 'lounge'), 'msg', String(doc.id))
  await tellMessage(req.payload, doc, operation, req)
  return doc
}

/** A message as it is now, to everyone in its chat who is connected. */
export async function tellMessage(payload: Payload, doc: ChatMessage, operation: 'create' | 'update' = 'update', req?: PayloadRequest) {
  if (nobodyListening()) return
  try {
    const m = toWire(doc, await imagesFor(payload, [doc], req))
    const gid = groupIdOf(m.room)
    if (gid) {
      const room = await payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, req })
      if (!room) return
      const profiles = operation === 'create' ? await profilesFor(payload, [m.by, m.reply?.by, m.sys?.uid], req) : undefined
      // open rooms are readable by everyone; the others only by their members and the team
      const members = [...(await memberUids(payload, gid, req))], { vis, preview } = roomVisibility(room)
      // non-members get it live only where they may read it: "read before joining" on, and the room visible to them
      const to = { staff: true, uids: members, all: preview && vis === 'public', signedIn: preview && vis === 'members' }
      const policy = await mediaPolicy(payload)
      // every client gets the message as they may see it (media locked / no saving per the room's rule)
      broadcastMsg({ base: { profiles }, m, policy, to, group: { id: gid, members, ...(m.sys ? { admins: await adminUids(payload, room, req) } : {}) } })
      return
    }
    const pair = pmMembers(m.room)
    if (m.room.startsWith('pm:')) {
      if (pair) broadcast({ type: 'msg', m, profiles: operation === 'create' ? await profilesFor(payload, [m.by, m.reply?.by], req) : undefined }, { uids: [...pair] })
      return
    }
    const dmMember = m.room.startsWith('dm:') ? m.room.slice(3) : null
    const profiles = operation === 'create' ? await profilesFor(payload, [m.by, m.reply?.by], req) : undefined
    // direct chats only go to that member and to staff; room messages go to everyone (media per the lounge's rule)
    if (dmMember) broadcast({ type: 'msg', m, profiles }, { staff: true, uids: [dmMember] })
    else broadcastMsg({ base: { profiles }, m, policy: await mediaPolicy(payload) })
    if (dmMember && operation === 'create') {
      const member = await payload.findByID({ collection: 'members', id: dmMember, depth: 0, overrideAccess: true, disableErrors: true, req })
      broadcast(
        { type: 'thread', uid: dmMember, info: { lastTs: m.ts, lastText: m.text.slice(0, 140), photo: !m.text && !!m.image, lastBy: m.by, lastSeen: member?.lastSeenAt ? Date.parse(member.lastSeenAt) : 0 }, profiles: await profilesFor(payload, [dmMember], req) },
        toStaff,
      )
    }
  } catch (e) {
    payload.logger.error({ err: e, msg: '[chat] message broadcast failed' })
  }
}

const ME_FIELDS = ['displayName', 'email', 'pmPolicy', 'chatPins', 'chatArchive', 'chatFolders', 'teams', 'avatarGradient', 'storyMuted', 'storyHidden', 'seenPolicy', 'readReceipts'] as const
export const onMemberChange: CollectionAfterChangeHook = async ({ doc, previousDoc, req, operation }) => {
  // my own settings changed (any of my devices): log it for the others (sync → me)
  if (operation === 'update' && (ME_FIELDS.some((f) => JSON.stringify(doc[f]) !== JSON.stringify(previousDoc?.[f])) || relKey(doc.avatar) !== relKey(previousDoc?.avatar))) {
    await logChange(req.payload, 'u:' + String(doc.id), 'me', String(doc.id))
  }
  if (nobodyListening() || operation !== 'update') return doc
  try {
    const id = String(doc.id)
    const modChanged = doc.status !== previousDoc?.status || doc.mutedUntil !== previousDoc?.mutedUntil
    if (modChanged) {
      broadcast({ type: 'mod', muted: await mutedMap(req.payload, req) })
      // the member's own tabs: refresh what they are allowed to do
      broadcast({ type: 'access', canPost: doc.status !== 'banned' }, toUid(id))
    }
    const roleChanged = relKey(doc.memberRole) !== relKey(previousDoc?.memberRole)
    if (roleChanged) broadcast({ type: 'rolesChanged' }, toUid(id)) // their chat reloads its rights
    if (roleChanged || doc.displayName !== previousDoc?.displayName || doc.avatarGradient !== previousDoc?.avatarGradient || relKey(doc.avatar) !== relKey(previousDoc?.avatar)) {
      broadcast({ type: 'profiles', profiles: await profilesFor(req.payload, [id], req) })
    }
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] member broadcast failed' })
  }
  return doc
}

export const onReportChange: CollectionAfterChangeHook = async ({ doc, req }) => {
  if (nobodyListening()) return doc
  try {
    broadcast({ type: 'reports', counts: await reportCounts(req.payload, req) }, toStaff)
    const reporter = doc.reporter && typeof doc.reporter === 'object' ? String(doc.reporter.id) : doc.reporter ? String(doc.reporter) : null
    if (reporter) broadcast({ type: 'myReports', ids: await myReports(req.payload, reporter, req) }, toUid(reporter))
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] report broadcast failed' })
  }
  return doc
}

export const onMatchesChange: CollectionAfterChangeHook & CollectionAfterDeleteHook = async ({ doc, req, context }) => {
  if (context?.footballSync) return doc   // the sync logs and broadcasts once per pass (broadcastMatches)
  await logChange(req.payload, 'board', 'board')
  if (nobodyListening()) return doc   // the API-Football sync broadcasts once per pass instead
  try {
    broadcast({ type: 'matches', matches: await activeMatches(req.payload, req) })
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] matches broadcast failed' })
  }
  return doc
}

/** Send the board's matches to every open page (used by the API-Football sync after a pass that changed something). */
export async function broadcastMatches(payload: import('payload').Payload) {
  await logChange(payload, 'board', 'board')
  if (nobodyListening()) return
  try {
    broadcast({ type: 'matches', matches: await activeMatches(payload) })
  } catch (e) {
    payload.logger.error({ err: e, msg: '[chat] matches broadcast failed' })
  }
}

/** A chat request changed → each of the two members gets their own view of it (declined / blocked stay invisible to the other side). */
export const onRequestChange: CollectionAfterChangeHook = async ({ doc, req }) => {
  const from = typeof doc.from === 'object' ? String(doc.from.id) : String(doc.from)
  const to = typeof doc.to === 'object' ? String(doc.to.id) : String(doc.to)
  await logChange(req.payload, 'u:' + from, 'rel', to)
  await logChange(req.payload, 'u:' + to, 'rel', from)
  if (nobodyListening()) return doc
  const is = doc.status === 'accepted' ? 'contact' as const : doc.status === 'blocked' ? 'blocked' as const : null
  setPrivacy(from, { pair: { uid: to, is } })   // (who sees whom online)
  setPrivacy(to, { pair: { uid: from, is } })
  try {
    const profiles = await profilesFor(req.payload, [from, to], req)
    const views = await bothViews(req.payload, [doc], req)
    for (const [me, other] of [[from, to], [to, from]]) {
      broadcast({ type: 'pm', uid: other, rel: views.find((v) => v.of === me)?.rel || { uid: other, status: 'none' }, profiles }, toUid(me))
    }
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] request broadcast failed' })
  }
  return doc
}

/** A request was deleted (cancelled / unblocked) → both members: no relation any more. */
export const onRequestDelete: CollectionAfterDeleteHook = async ({ doc, req }) => {
  const from = typeof doc.from === 'object' ? String(doc.from.id) : String(doc.from)
  const to = typeof doc.to === 'object' ? String(doc.to.id) : String(doc.to)
  await logChange(req.payload, 'u:' + from, 'rel', to)
  await logChange(req.payload, 'u:' + to, 'rel', from)
  if (nobodyListening()) return doc
  setPrivacy(from, { pair: { uid: to, is: null } })
  setPrivacy(to, { pair: { uid: from, is: null } })
  broadcast({ type: 'pm', uid: to, rel: { uid: to, status: 'none' } }, toUid(from))
  broadcast({ type: 'pm', uid: from, rel: { uid: from, status: 'none' } }, toUid(to))
  return doc
}

/** A group / channel or a membership changed → every open chat refreshes its room list (cheap: one small request each). */
let groupsTimer: ReturnType<typeof setTimeout> | null = null
function announceGroups() {
  if (groupsTimer) return
  groupsTimer = setTimeout(() => { groupsTimer = null; broadcast({ type: 'groups' }) }, 200)
}
export const onRoomChange: CollectionAfterChangeHook & CollectionAfterDeleteHook = async ({ doc, req }) => {
  await logChange(req.payload, 'g:' + String(doc.id), 'groups', String(doc.id))
  clearChatCache('media')   // a room's picture / voice rule may have changed
  if (!nobodyListening()) announceGroups()
  return doc
}
export const onRoomMemberChange: CollectionAfterChangeHook & CollectionAfterDeleteHook = async ({ doc, req, ...rest }) => {
  // joined, left, removed, made admin…: that member's list of groups changed
  const member = doc.member && typeof doc.member === 'object' ? String(doc.member.id) : doc.member ? String(doc.member) : ''
  if (member) await logChange(req.payload, 'u:' + member, 'groups', relKey(doc.room))
  // their answers show as badges: who was away reads them when catching up
  const before = (rest as { previousDoc?: { status?: string; answers?: unknown } }).previousDoc
  if (doc.status === 'member' && doc.answers && Object.keys(doc.answers).length && 'previousDoc' in rest
    && (before?.status !== 'member' || JSON.stringify(before.answers ?? null) !== JSON.stringify(doc.answers))) await logChange(req.payload, 'g:' + relKey(doc.room), 'groups', relKey(doc.room))
  if (!nobodyListening()) announceGroups()
  return doc
}

/** An account was deleted → close its live connections (otherwise it would still look "online"). */
export const onMemberDelete: CollectionAfterDeleteHook = async ({ doc }) => {
  dropUid(String(doc.id))
  return doc
}

/** A member role changed → forget cached rights; every open chat refreshes (rights, badges). */
export const onRolesChange: CollectionAfterChangeHook & CollectionAfterDeleteHook = async ({ doc }) => {
  clearChatCache('roles')
  if (!nobodyListening()) broadcast({ type: 'rolesChanged' })
  return doc
}
