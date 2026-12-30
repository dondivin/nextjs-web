import type { CollectionBeforeDeleteHook, Payload, PayloadRequest } from 'payload'
import { forgetInCalls } from './group-calls'

/*
 * A member's account is deleted (by themselves from the app, J5, or by the team in the back office): forget what belongs
 * to them, keep what belongs to others.
 *  - rooms: they leave every room; a room they own passes to one of its admins, else to its longest member; a room
 *    left with nobody is archived (messages kept, as the team may need them)
 *  - gone: chat requests (both ways), push sign-ups, stickers, read receipts, password resets, their photo, stories and
 *    their files, earlier versions of their edited messages, their name in others' story mute / hide lists
 *  - kept: messages they sent (others' conversations; shown as "Deleted account"), their reactions and poll votes, reports about them (moderation)
 * Runs before the delete; never throws (a failed clean-up must not block deleting the account).
 */
export async function forgetMember(payload: Payload, id: string, req?: PayloadRequest) {
  const where = (field: string) => ({ [field]: { equals: id } })
  const memberships = await payload.find({ collection: 'chat-room-members', where: where('member'), pagination: false, depth: 0, overrideAccess: true, req })
  const owned = await payload.find({ collection: 'chat-rooms', where: where('owner'), pagination: false, depth: 0, overrideAccess: true, req })
  for (const room of owned.docs) {
    const rid = String(room.id)
    const others = await payload.find({
      collection: 'chat-room-members',
      where: { and: [{ room: { equals: rid } }, { member: { not_equals: id } }, { status: { equals: 'member' } }] },
      sort: 'createdAt', pagination: false, depth: 0, overrideAccess: true, req,
    })
    const heir = others.docs.find((m) => m.admin) || others.docs[0]
    if (heir) {
      const uid = typeof heir.member === 'object' ? String(heir.member.id) : String(heir.member)
      await payload.update({ collection: 'chat-rooms', id: rid, data: { owner: uid }, overrideAccess: true, req })
      if (!heir.admin) await payload.update({ collection: 'chat-room-members', id: heir.id, data: { admin: true }, overrideAccess: true, req })
    } else {
      await payload.update({ collection: 'chat-rooms', id: rid, data: { owner: null, active: false }, overrideAccess: true, req })
    }
  }
  if (memberships.docs.length) await payload.delete({ collection: 'chat-room-members', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'chat-requests', where: { or: [where('from'), where('to')] }, overrideAccess: true, req })
  await payload.delete({ collection: 'push-subscriptions', where: { and: [{ kind: { equals: 'member' } }, where('uid')] }, overrideAccess: true, req })
  await payload.delete({ collection: 'member-stickers', where: where('owner'), overrideAccess: true, req })
  await payload.delete({ collection: 'chat-receipts', where: where('reader'), overrideAccess: true, req })
  await payload.delete({ collection: 'password-resets', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'predictions', where: where('member'), overrideAccess: true, req })
  // sign-in, devices, encryption keys and boxes, stories, backups, calls (src/chat/auth.ts, e2ee.ts, stories.ts, backup.ts, calls.ts)
  await payload.delete({ collection: 'member-devices', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'auth-challenges', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'e2ee-identities', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'e2ee-prekeys', where: where('member'), overrideAccess: true, req })
  await payload.delete({ collection: 'e2ee-inbox', where: { or: [where('to'), where('from')] }, overrideAccess: true, req })
  const mine = await payload.find({ collection: 'stories', where: where('author'), pagination: false, depth: 0, overrideAccess: true, req })
  for (const s of mine.docs) {
    for (const f of [s.media, s.thumb]) { const fid = f && typeof f === 'object' ? String(f.id) : f ? String(f) : ''; if (fid) await payload.delete({ collection: 'story-media', id: fid, overrideAccess: true, req }).catch(() => {}) }
    for (const f of [s.file, s.thumbFile, s.overlayFile]) { const fid = f && typeof f === 'object' ? String(f.id) : f ? String(f) : ''; if (fid) await payload.delete({ collection: 'story-files', id: fid, overrideAccess: true, req }).catch(() => {}) }
    await payload.delete({ collection: 'story-views', where: { story: { equals: s.id } }, overrideAccess: true, req })
  }
  await payload.delete({ collection: 'stories', where: where('author'), overrideAccess: true, req })
  await payload.delete({ collection: 'story-views', where: where('viewer'), overrideAccess: true, req })
  await payload.delete({ collection: 'backups', where: where('member'), overrideAccess: true, req })
  await forgetInCalls(payload, id)
  await payload.delete({ collection: 'calls', where: { or: [where('caller'), where('callee')] }, overrideAccess: true, req })
  await payload.delete({ collection: 'story-files', where: where('owner'), overrideAccess: true, req })   // (unattached ones)
  await payload.delete({ collection: 'chat-files', where: { and: [where('owner'), { used: { not_equals: true } }] }, overrideAccess: true, req })
  // their earlier versions of edited messages (like the messages themselves, what others see now stays)
  await payload.delete({ collection: 'chat-message-edits', where: where('by'), overrideAccess: true, req })
  // others' story lists that name them
  for (const field of ['storyMuted', 'storyHidden'] as const) {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    await ((payload.db as any).collections.members).updateMany({ [field]: id }, { $pull: { [field]: id } }).catch(() => {})
  }
}

/** Members' beforeDelete hook: the clean-up above, then the photo (after, the account itself goes). */
export const onMemberBeforeDelete: CollectionBeforeDeleteHook = async ({ id, req }) => {
  try {
    const m = await req.payload.findByID({ collection: 'members', id, depth: 0, overrideAccess: true, disableErrors: true, req })
    await forgetMember(req.payload, String(id), req)
    const photo = m?.avatar ? (typeof m.avatar === 'object' ? String(m.avatar.id) : String(m.avatar)) : null
    if (photo) await req.payload.delete({ collection: 'media', id: photo, overrideAccess: true, req }).catch(() => {})
  } catch (e) {
    req.payload.logger.error({ err: e, msg: '[chat] member clean-up failed' })
  }
}
