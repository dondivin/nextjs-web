import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'
import { mediaReadWhere } from '../../chat/media-policy'

/*
 * End-to-end encryption for private chats and private groups (src/chat/e2ee.ts). The server only keeps public keys and
 * sealed boxes it cannot open: the private keys never leave the member's device.
 */
const teamReads = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')
/** an upload of encrypted bytes is always stored (and served) as application/octet-stream */
export const opaque = ({ data }: { data: Record<string, unknown> }) => { if (data && 'mimeType' in data) data.mimeType = 'application/octet-stream'; return data }
const serverOnly = { read: teamReads, create: () => false, update: () => false, delete: () => false }

/** The public identity of one device of a member (`n`, as in member-devices): its long-term key and signed pre-key. One per
 *  (member, n): the index is made in src/chat/e2ee.ts. */
export const E2eeIdentities: CollectionConfig = {
  slug: 'e2ee-identities',
  labels: { singular: 'Encryption identity', plural: 'Encryption identities' },
  admin: { group: 'Chat', hidden: true },
  access: serverOnly,
  fields: [
    { name: 'member', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'n', type: 'number', defaultValue: 1 },
    { name: 'deviceId', type: 'text', required: true },
    { name: 'linkSig', type: 'text', admin: { description: 'Linked devices: the main phone\'s signature of this identity (base64). None: not approved yet' } },
    { name: 'registrationId', type: 'number', required: true },
    { name: 'identityKey', type: 'text', required: true, admin: { description: 'Public key, base64' } },
    { name: 'signedPreKey', type: 'json', required: true, admin: { description: '{ keyId, publicKey, signature } (base64)' } },
    { name: 'changedAt', type: 'date', admin: { description: 'When the identity key last changed (new device)' } },
  ],
}

/** One-time pre-keys: each is handed out once (to start a session with this member) and then deleted. */
export const E2eePreKeys: CollectionConfig = {
  slug: 'e2ee-prekeys',
  admin: { hidden: true },
  access: serverOnly,
  fields: [
    { name: 'member', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'deviceId', type: 'text', required: true },
    { name: 'keyId', type: 'number', required: true },
    { name: 'publicKey', type: 'text', required: true },
  ],
}

/**
 * Sealed boxes from one member to another, outside any chat: group sender keys, session resets. The recipient takes them
 * and acknowledges them (then they go); unclaimed ones go after 30 days.
 */
export const E2eeInbox: CollectionConfig = {
  slug: 'e2ee-inbox',
  admin: { hidden: true },
  access: serverOnly,
  fields: [
    { name: 'to', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'toN', type: 'number', defaultValue: 1, admin: { description: 'Which device of theirs' } },
    { name: 'from', type: 'relationship', relationTo: 'members', required: true },
    { name: 'fromN', type: 'number', defaultValue: 1 },
    { name: 'kind', type: 'select', required: true, options: ['senderkey', 'session', 'story', 'own', 'other'].map((v) => ({ label: v, value: v })) },
    { name: 'room', type: 'text', admin: { description: 'The group it is about (g:<id>), for sender keys' } },
    { name: 'body', type: 'textarea', required: true },
  ],
}

/**
 * Encrypted attachments (photos, videos, voice, files) of end-to-end encrypted chats: opaque bytes for the server. The key
 * travels inside the encrypted message. Downloadable by the conversation's people (same rule as chat pictures).
 */
export const ChatFiles: CollectionConfig = {
  slug: 'chat-files',
  labels: { singular: 'Encrypted file', plural: 'Encrypted files' },
  admin: { group: 'Chat', defaultColumns: ['filename', 'room', 'filesize', 'createdAt'] },
  defaultSort: '-createdAt',
  access: {
    read: async ({ req }) => mediaReadWhere(req.payload, req.user as { collection?: string; id?: string | number } | null, hasRole(req.user as never, 'moderator')),
    create: () => false,
    update: () => false,
    delete: ({ req }) => hasRole(req.user as never, 'moderator'),
  },
  // opaque bytes: no type check (random bytes look like anything), and always served as a download type, so nothing
  // uploaded here can be opened as a page of this site
  upload: { allowRestrictedFileTypes: true },
  hooks: { beforeChange: [opaque] },
  fields: [
    { name: 'room', type: 'text', required: true, index: true },
    { name: 'owner', type: 'relationship', relationTo: 'members', index: true },
    { name: 'used', type: 'checkbox', defaultValue: false, index: true, admin: { description: 'Attached to a message (unattached uploads go after a day)' } },
    { name: 'kind', type: 'select', options: ['image', 'voice', 'video', 'doc'], admin: { description: 'What the phone says it is (sets the size limit)' } },
    { name: 'sha256', type: 'text', admin: { description: 'SHA-256 of the encrypted bytes (hex), checked on upload' } },
  ],
}
