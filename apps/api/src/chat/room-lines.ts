import type { Payload } from 'payload'
import { en } from '../i18n/strings'
import { profilesFor } from './data'
import { groupRoom, setMembership } from './groups'
import { PEOPLE, type Place, type RoomLine } from './line-rules'

/* Writing the lines a group or a channel has about itself (what they are and who reads them: line-rules.ts). */

/** The rooms a member is in, and where they are an admin. */
export async function placesOf(payload: Payload, uid: string | null): Promise<Map<string, Place>> {
  if (!uid) return new Map()
  const res = await payload.find({ collection: 'chat-room-members', where: { and: [{ member: { equals: uid } }, { status: { equals: 'member' } }] }, pagination: false, depth: 0, overrideAccess: true, select: { room: true, admin: true } })
  return new Map(res.docs.map((d) => [String(typeof d.room === 'object' ? d.room.id : d.room), { member: true, admin: !!d.admin }]))
}

const fill = (key: string, v: Record<string, string>) => (en[key as keyof typeof en] || key).replace(/\{(\w+)\}/g, (m, n) => v[n] ?? m)
function wording(line: RoomLine, by: string, other: string, kind?: string | null) {
  const v = { name: by, by, what: line.what || '' }
  switch (line.k) {
    case 'created': return fill(kind === 'channel' ? 'sys.created.channel' : 'sys.created', v)
    case 'photo': return fill(line.off ? 'sys.photoOff' : 'sys.photo', v)
    case 'invited': return fill('sys.invited', { name: by, by: other })
    case 'accepted': case 'added': case 'removed': return fill('sys.' + line.k, { by, name: other })
    case 'admin': return fill(line.off ? 'sys.adminOff' : 'sys.admin', v)
    default: return fill('sys.' + line.k, v)
  }
}

/** Write one. It never fails what it tells about: the person has joined, whatever happens to the line. */
export async function roomLine(payload: Payload, room: { id: string | number; kind?: string | null }, by: { uid: string; staff?: boolean } | null, line: RoomLine) {
  if (!by || (room.kind === 'channel' && PEOPLE.includes(line.k))) return
  try {
    const names = await profilesFor(payload, [by.uid, line.uid])
    await payload.create({
      collection: 'chat-messages', overrideAccess: true,
      data: {
        room: groupRoom(String(room.id)), ...(by.staff ? { staffAuthor: by.uid, isMod: true } : { author: by.uid }),
        text: wording(line, names[by.uid]?.name || '', (line.uid && names[line.uid]?.name) || '', room.kind), note: line,
      },
    })
  } catch (e) {
    payload.logger.error({ err: e, msg: '[chat] room line not written' })
  }
}

/** What changed in a room's details, one line each. */
export async function roomChanged(payload: Payload, was: { id: string | number; kind?: string | null; name: string; description?: string | null }, now: { name?: string; description?: string | null }, by: { uid: string; staff?: boolean } | null) {
  if (now.name !== undefined && now.name.trim() !== was.name.trim()) await roomLine(payload, was, by, { k: 'name', what: now.name.trim() })
  if (now.description !== undefined && (now.description || '').trim() !== (was.description || '').trim()) await roomLine(payload, was, by, { k: 'about' })
}

type Room = { id: string | number; kind?: string | null }
type Doer = { uid: string; staff?: boolean } | null
/** An admin lets someone in: who asked to join is accepted, anyone else is added. */
export async function letIn(payload: Payload, room: Room, uid: string, by: Doer) {
  const { was } = await setMembership(payload, String(room.id), uid, 'member')
  if (was !== 'member') await roomLine(payload, room, by, { k: was === 'requested' ? 'accepted' : 'added', uid })
}
/** An admin takes someone out, or says no to who isn't in yet (nobody hears about that). */
export async function takeOut(payload: Payload, room: Room, uid: string, by: Doer) {
  const { was } = await setMembership(payload, String(room.id), uid, null)
  if (was === 'member') await roomLine(payload, room, by, { k: 'removed', uid })
}
