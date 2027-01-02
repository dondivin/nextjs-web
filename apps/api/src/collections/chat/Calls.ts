import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'

/*
 * 1-to-1 voice and video calls between members with an accepted private chat (src/chat/calls.ts). The call itself goes
 * phone to phone (WebRTC, encrypted by the phones); the server only rings, passes the connection details and keeps this
 * record (the call history).
 */
const team = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')

export const Calls: CollectionConfig = {
  slug: 'calls',
  labels: { singular: 'Call', plural: 'Calls' },
  admin: { group: 'Chat', defaultColumns: ['caller', 'callee', 'kind', 'status', 'duration', 'createdAt'] },
  defaultSort: '-createdAt',
  access: { read: team, create: () => false, update: () => false, delete: team },
  fields: [
    { name: 'caller', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'callee', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'kind', type: 'select', required: true, options: [{ label: 'Voice', value: 'voice' }, { label: 'Video', value: 'video' }] },
    {
      name: 'status', type: 'select', required: true, defaultValue: 'ringing', index: true,
      options: ['ringing', 'accepted', 'ended', 'missed', 'declined', 'cancelled', 'busy', 'failed'].map((v) => ({ label: v, value: v })),
    },
    { name: 'answeredAt', type: 'date' },
    { name: 'endedAt', type: 'date' },
    { name: 'duration', type: 'number', admin: { description: 'Seconds talked' } },
    { name: 'endedBy', type: 'relationship', relationTo: 'members' },
    // while it rings: the caller's offer and early connection candidates, for a callee whose app opens from the push
    { name: 'offer', type: 'textarea', admin: { hidden: true } },
    { name: 'early', type: 'json', admin: { hidden: true } },
    { name: 'adds', type: 'json', admin: { hidden: true, description: 'Member ids whose app can add people to the call' } },
    { name: 'moved', type: 'text', admin: { readOnly: true, description: 'People were added: the group call it went on in' } },
    { name: 'hiddenFor', type: 'json', admin: { hidden: true, description: 'Members who removed it from their history' } },
  ],
}
