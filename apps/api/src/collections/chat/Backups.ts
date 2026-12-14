import type { CollectionConfig } from 'payload'
import { opaque } from './E2ee'

/*
 * Encrypted chat backups (src/chat/backup.ts): the phone encrypts its chat history with a key only the member knows (from
 * their backup password) and uploads it here; a new phone downloads it and opens it with the same password. The server
 * cannot read it. One per account (a new one replaces the old). Only its owner can download it — not even the team.
 */
export const Backups: CollectionConfig = {
  slug: 'backups',
  labels: { singular: 'Backup', plural: 'Backups' },
  admin: { group: 'Chat', defaultColumns: ['member', 'filesize', 'createdAt'] },
  access: {
    read: ({ req }) => (req.user?.collection === 'members' ? { member: { equals: req.user.id } } : false),
    create: () => false,
    update: () => false,
    delete: () => false,
  },
  upload: { allowRestrictedFileTypes: true },   // opaque bytes: see chat-files
  hooks: { beforeChange: [opaque] },
  fields: [
    { name: 'member', type: 'relationship', relationTo: 'members', required: true, unique: true, index: true },
    { name: 'deviceId', type: 'text' },
    { name: 'version', type: 'number', defaultValue: 1 },
    { name: 'meta', type: 'json', admin: { description: 'What the phone says is inside (counts, app version): not checked' } },
    { name: 'keyCheck', type: 'text', admin: { hidden: true, description: 'Lets the phone tell a wrong password before downloading' } },
    { name: 'sha256', type: 'text', admin: { readOnly: true, description: 'SHA-256 of the encrypted backup (hex), checked on upload' } },
  ],
}
