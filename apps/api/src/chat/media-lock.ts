import type { WireMsg } from './data'
import type { MediaPolicy, RoomMedia } from './media-policy'
import type { Viewer } from './hub'

/* The media rules themselves (pure functions; media-policy.ts loads the settings). */

/** The rule for a stored room ('lounge', a match id, 'g:<id>'); null for private rooms (dm / pm: always their own people). */
export function roomMedia(policy: MediaPolicy, room: string): RoomMedia | null {
  if (room.startsWith('dm:') || room.startsWith('pm:')) return null
  if (room.startsWith('g:')) return policy.groups[room.slice(2)] || { view: 'everyone', save: true }
  return policy.lounge
}

/** Why this viewer can't see a room's media, or null when they can. inGroup = they joined that group. */
export function mediaLock(viewer: Viewer, room: string, rm: RoomMedia | null, inGroup: boolean): null | 'signin' | 'group' | 'team' | 'none' {
  if (!rm || viewer.kind === 'staff') return null
  if (rm.view === 'none') return 'none'
  if (rm.view === 'team') return 'team'
  if (rm.view === 'members') {
    if (room.startsWith('g:')) return inGroup ? null : 'group'
    return viewer.kind === 'member' ? null : 'signin'
  }
  return null
}

/** A message as this viewer may receive it: media replaced by a lock when they may not see it; nosave when saving is off. */
export function lockWire(w: WireMsg, viewer: Viewer, policy: MediaPolicy, groups: Set<string>): WireMsg {
  const rm = roomMedia(policy, w.room)
  if (!rm) return w
  let out = w
  if (w.image || w.voice || w.video || w.doc) {
    const lock = mediaLock(viewer, w.room, rm, w.room.startsWith('g:') && groups.has(w.room.slice(2)))
    if (lock) out = { ...w, image: undefined, voice: undefined, video: undefined, doc: undefined, locked: { kind: w.image ? 'photo' : w.voice ? 'voice' : w.video ? 'video' : 'doc', why: lock } }
  }
  if (!rm.save && viewer.kind !== 'staff' && (out.image || out.voice || out.video || out.doc)) out = { ...out, nosave: true }
  if (out.reply?.thumb && mediaLock(viewer, w.room, rm, w.room.startsWith('g:') && groups.has(w.room.slice(2)))) out = { ...out, reply: { ...out.reply, thumb: undefined } }
  return out
}
