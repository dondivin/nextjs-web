import type { CollectionBeforeDeleteHook, Payload, PayloadRequest } from 'payload'

/*
 * A member's account is deleted (by themselves from the app, J5, or by the team in the back office): forget what belongs
 * to them, keep what belongs to others.
 *  - rooms: they leave every room; a room they own passes to one of its admins, else to its longest member; a room
 *    left with nobody is archived (messages kept, as the team may need them)
 *  - gone: chat requests (both ways), push sign-ups, stickers, read receipts, password resets, their photo
 *  - kept: messages they sent (others' conversations; shown as "Deleted account"), reports about them (moderation)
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
