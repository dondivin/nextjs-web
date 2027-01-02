import type { Payload } from 'payload'
import { en } from '../i18n/strings'
import { profilesFor } from './data'
import { groupRoom } from './groups'
import { onceIn } from './once'
import { findPair, pmRoom } from './pm'
import { pushForMessage, pushToMember } from './push'
import { perMinute } from './rate'
import { timerOf } from './timers'

/*
 * Someone is invited to a group or a channel: they read it in their private chat with who invites them, as a message with a
 * card (`invite` on the wire), which notifies like any other. The team's invitations come in the help chat.
 *  - The card only says which room: whether it can still be joined is in the person's own list of groups (`groups`, status
 *    `invited`), so an invitation taken back stops working wherever it is.
 *  - Written by the server, also in an end-to-end encrypted chat (like the line of a call): it knows who invites whom anyway.
 *  - Without a private chat there is nowhere to write it: they get a notification, and the app lists it with the requests.
 *  - `text` is for app 1.0.8 and before.
 */
type Room = { id: string | number; name: string; kind?: string | null; gradient?: string | null }
type Inviter = { uid: string; staff?: boolean }

/** the same person invited again to the same room within the hour (taken back, asked again): the first message still works */
const firstTime = onceIn('invite', 3600e3)

/** people the inviter doesn't chat with: only so many of them are notified a minute (the rest find it with their requests) */
const strangers = perMinute(20)

/** may `by` invite `uid`? not when one of them blocked the other */
export async function mayInvite(payload: Payload, by: Inviter, uid: string) {
  return !!by.staff || (await findPair(payload, by.uid, uid))?.status !== 'blocked'
}

/** Tell them. It never fails the invitation itself. */
export async function tellInvited(payload: Payload, room: Room, uid: string, by: Inviter) {
  if (by.uid === uid || !(await firstTime(`${by.uid}>${uid}@${room.id}`))) return
  try {
    const channel = room.kind === 'channel', name = (await profilesFor(payload, [by.uid]))[by.uid]?.name || ''
    const where = by.staff ? 'dm:' + uid : (await findPair(payload, by.uid, uid))?.status === 'accepted' ? pmRoom(by.uid, uid) : null
    if (!where) {
      if (!strangers(by.uid)) return
      const key = channel ? 'invite.push.channel' : 'invite.push', vars = { name: room.name }
      await pushToMember(payload, uid, { title: name.slice(0, 40), body: en[key].replace('{name}', room.name), tag: 'invite:' + room.id, data: { kind: 'invite', room: groupRoom(String(room.id)) }, face: by.uid, i18n: { key, vars } })
      return
    }
    const timer = await timerOf(payload, where)
    const doc = await payload.create({
      collection: 'chat-messages', overrideAccess: true,
      data: {
        room: where, ...(by.staff ? { staffAuthor: by.uid, isMod: true } : { author: by.uid }),
        text: en[channel ? 'groups.gate.invited.channel' : 'groups.gate.invited'].replace('{name}', room.name),
        card: JSON.stringify({ invite: { id: String(room.id), name: room.name, kind: channel ? 'channel' : 'group', ...(room.gradient ? { gradient: room.gradient } : {}) } }),
        ...(timer ? { expiresAt: new Date(Date.now() + timer * 1000).toISOString() } : {}),
      },
    })
    pushForMessage(payload, {
      id: String(doc.id), room: where, text: room.name, kind: channel ? 'inviteChannel' : 'invite',
      authorKind: by.staff ? 'staff' : 'member', authorUid: by.uid, authorName: name.slice(0, 40), expiresAt: doc.expiresAt ? Date.parse(String(doc.expiresAt)) : null,
    })
  } catch (e) {
    firstTime.forget(`${by.uid}>${uid}@${room.id}`)
    payload.logger.error({ err: e, msg: '[chat] invitation not told' })
  }
}
