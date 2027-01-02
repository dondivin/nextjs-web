import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'

/*
 * Voice and video calls inside a group, or of several people without one (src/chat/group-calls.ts). The sound and the pictures go from phone to phone
 * (WebRTC, encrypted by the phones); the server keeps who is in the call, passes the connection details and keeps this
 * record. Written only there, one step at a time in the database (two people joining at once both count).
 */
const team = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')

export const GroupCalls: CollectionConfig = {
  slug: 'group-calls',
  labels: { singular: 'Group call', plural: 'Group calls' },
  admin: { group: 'Chat', defaultColumns: ['room', 'starter', 'kind', 'status', 'duration', 'createdAt'] },
  defaultSort: '-createdAt',
  access: { read: team, create: () => false, update: () => false, delete: team },
  fields: [
    // the room's id while the call is on, so a room can't have two at once; `<room>:<call>` once it is over
    { name: 'key', type: 'text', required: true, unique: true, admin: { hidden: true } },
    { name: 'room', type: 'text', required: true, index: true },
    { name: 'starter', type: 'relationship', relationTo: 'members' },
    { name: 'kind', type: 'select', required: true, options: [{ label: 'Voice', value: 'voice' }, { label: 'Video', value: 'video' }] },
    { name: 'status', type: 'select', required: true, defaultValue: 'live', index: true, options: ['live', 'ended'].map((v) => ({ label: v, value: v })) },
    { name: 'live', type: 'json', admin: { hidden: true, description: 'Who is in it now: [{ uid, sid, cam, mic, beat }]' } },
    { name: 'joined', type: 'json', admin: { readOnly: true, description: 'Member ids who took part' } },
    { name: 'rung', type: 'json', admin: { hidden: true, description: 'Member ids whose phone rang' } },
    { name: 'people', type: 'json', admin: { readOnly: true, description: 'A call without a group: the member ids asked into it' } },
    { name: 'rings', type: 'json', admin: { hidden: true, description: 'Without a group, whose phone rings now: [{ uid, by, at }]' } },
    { name: 'talkedAt', type: 'date', admin: { description: 'When a second person came in' } },
    { name: 'endedAt', type: 'date' },
    { name: 'duration', type: 'number', admin: { description: 'Seconds talked' } },
    { name: 'line', type: 'text', admin: { hidden: true, description: 'Its line in the group chat (message id)' } },
    { name: 'hiddenFor', type: 'json', admin: { hidden: true, description: 'Members who removed it from their history' } },
  ],
}
