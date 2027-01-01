import type { Where } from 'payload'
import type { WireMsg } from './data'
import type { Viewer } from './hub'
import type { MediaPolicy } from './media-policy'

/*
 * The lines a group or a channel writes about itself ("Ana joined, invited by Ben", "Ana changed the name to …"): messages
 * whose `note` holds what happened. The app words them from it (`sys` on the wire); `text` is for what doesn't know them
 * (app 1.0.6 and before). `by` is who did it; `uid` the other person:
 *   created · name (what: the new one) · photo (off: taken away) · about        the room itself
 *   joined · link (with its invite link) · invited (uid: who invited them) · left      by: the person
 *   accepted · added · removed                                                 by: the admin, uid: the person
 *   admin (off: no longer)                                                     by: who did it, uid: the person
 * Who reads them: the room's own, everyone who can read it. Those about people: its members, and only its admins (and the
 * person themself) where members can't see each other; never someone reading before joining. `admin`: that person alone.
 * The team reads them all. A channel has none about people: its followers don't know who else follows it.
 */
export type RoomLine = { k: 'created' | 'name' | 'photo' | 'about' | 'joined' | 'link' | 'invited' | 'left' | 'accepted' | 'added' | 'removed' | 'admin'; uid?: string; what?: string; off?: boolean }
export const PEOPLE = ['joined', 'link', 'invited', 'left', 'accepted', 'added', 'removed']
export const isRoomLine = (k: unknown) => typeof k === 'string' && [...PEOPLE, 'created', 'name', 'photo', 'about', 'admin'].includes(k)

/** What a person is to a room, for its lines. */
export type Place = { member: boolean; admin: boolean }

/** May this viewer read that message? (true for everything that isn't one of these lines) */
export function seesLine(w: WireMsg, viewer: Viewer, policy: MediaPolicy, at: (room: string) => Place | undefined): boolean {
  const s = w.sys
  if (!s || viewer.kind === 'staff') return true
  const me = viewer.uid
  if (s.k === 'admin') return !!me && s.uid === me
  if (!PEOPLE.includes(s.k)) return true
  if (me && (w.by === me || s.uid === me)) return true
  const id = w.room.slice(2), place = at(id)   // (only groups and channels have them: g:<id>)
  return !!place?.member && (place.admin || policy.open.includes(id))
}

/** The same rule for a query of one room's messages (null: nothing to leave out), so a page is never short. */
export function linesWhere(viewer: Viewer, place: Place, open: boolean): Where | null {
  if (viewer.kind === 'staff') return null
  const mine: Where[] = viewer.uid ? [{ 'note.uid': { equals: viewer.uid } }] : []
  if (place.member && (place.admin || open)) return { or: [{ 'note.k': { not_equals: 'admin' } }, ...mine] }
  const byMe: Where[] = viewer.uid ? [{ and: [{ author: { equals: viewer.uid } }, { 'note.k': { not_equals: 'admin' } }] }] : []
  return { or: [{ 'note.k': { not_in: [...PEOPLE, 'admin'] } }, ...byMe, ...mine] }
}
