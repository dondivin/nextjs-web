import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'

/*
 * Sign-in with a one-time code (src/chat/auth.ts): one main phone per account, and linked devices it approved
 * (src/chat/devices.ts).
 * Written only by the server; the team can read them in the back office (Chat → Sign-ins / Devices) to help a member.
 */
const teamReads = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')

/**
 * One sign-in attempt: an email, the device asking, the code (sent by email, or shown on the device already signed in)
 * and how far it went. Kept a day after it ends (TTL index on `expiresAt` + 1 day, made by src/chat/auth.ts).
 */
export const AuthChallenges: CollectionConfig = {
  slug: 'auth-challenges',
  labels: { singular: 'Sign-in', plural: 'Sign-ins' },
  admin: { group: 'Chat', defaultColumns: ['email', 'deviceName', 'via', 'status', 'createdAt'], useAsTitle: 'email' },
  defaultSort: '-createdAt',
  access: { read: teamReads, create: () => false, update: () => false, delete: teamReads },
  fields: [
    { name: 'email', type: 'text', required: true, index: true },
    { name: 'member', type: 'relationship', relationTo: 'members', index: true, admin: { description: 'Empty: a new account (the person picks a name after the code)' } },
    { name: 'deviceId', type: 'text', required: true, admin: { description: 'The asking device (an id made by the app when installed)' } },
    { name: 'deviceKey', type: 'text', admin: { hidden: true, description: 'Public key of the asking device: becomes the device\'s key when the sign-in ends (new tokens without a code)' } },
    { name: 'deviceName', type: 'text' },
    { name: 'platform', type: 'select', options: ['ios', 'android', 'web'].map((v) => ({ label: v, value: v })) },
    { name: 'appVersion', type: 'text' },
    { name: 'via', type: 'select', required: true, options: [{ label: 'Email', value: 'email' }, { label: 'Other device', value: 'device' }], admin: { description: 'Where the code was sent' } },
    { name: 'stage', type: 'select', required: true, defaultValue: 'code', options: ['code', 'password', 'name', 'devices', 'done', 'denied', 'expired'].map((v) => ({ label: v, value: v })) },
    { name: 'canLink', type: 'checkbox', admin: { hidden: true, description: 'The asking app can be used next to the phone already signed in' } },
    { name: 'codeHash', type: 'text', admin: { hidden: true }, access: { read: () => false } },
    { name: 'linkHash', type: 'text', admin: { hidden: true, description: 'The sign-in link of the email (its secret part, hashed)' }, access: { read: () => false } },
    { name: 'codeBox', type: 'text', admin: { hidden: true, description: 'The code, encrypted (only for codes shown on the other device)' }, access: { read: () => false } },
    { name: 'tokenHash', type: 'text', admin: { hidden: true }, access: { read: () => false } },
    { name: 'tries', type: 'number', defaultValue: 0, admin: { description: 'Wrong codes' } },
    { name: 'pwTries', type: 'number', defaultValue: 0, admin: { description: 'Wrong two-step passwords' } },
    { name: 'sends', type: 'number', defaultValue: 1 },
    { name: 'sentAt', type: 'date' },
    { name: 'expiresAt', type: 'date', required: true, index: true },
  ],
}

/**
 * The devices an account signed in on. The active ones: the main phone (`n` 1) and the devices linked to it (`n` 2 and up,
 * never given twice). Signing in as the main phone replaces them all. The rest is the sign-in history (Settings → Devices).
 */
export const MemberDevices: CollectionConfig = {
  slug: 'member-devices',
  labels: { singular: 'Device', plural: 'Devices' },
  admin: { group: 'Chat', defaultColumns: ['member', 'name', 'platform', 'active', 'signedInAt', 'lastSeenAt'] },
  defaultSort: '-signedInAt',
  access: { read: teamReads, create: () => false, update: () => false, delete: teamReads },
  fields: [
    { name: 'member', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'deviceId', type: 'text', required: true, index: true },
    { name: 'name', type: 'text', admin: { description: 'As the device calls itself (e.g. "Pixel 8", "iPhone 15", "Chrome on Windows")' } },
    { name: 'platform', type: 'select', options: ['ios', 'android', 'web'].map((v) => ({ label: v, value: v })) },
    { name: 'appVersion', type: 'text' },
    { name: 'sid', type: 'text', index: true, admin: { hidden: true, description: 'Its sign-in session' }, access: { read: () => false } },
    { name: 'publicKey', type: 'text', admin: { hidden: true, description: 'Public key of the device (P-256, made on the phone, the private half never leaves it). The phone signs a proof with it to get a new token when the old one has run out (`session-renew`).' } },
    { name: 'lastProofAt', type: 'number', admin: { hidden: true, description: 'Time (ms) of the last proof: a proof is accepted once' } },
    { name: 'active', type: 'checkbox', defaultValue: false, index: true },
    { name: 'n', type: 'number', defaultValue: 1, admin: { description: '1 = the main phone, 2 and up = linked to it' } },
    { name: 'link', type: 'select', options: [{ label: 'Waiting for the main phone', value: 'waiting' }, { label: 'Approved', value: 'ok' }], admin: { description: 'Linked devices only: approved on the main phone?' } },
    { name: 'signedInAt', type: 'date' },
    { name: 'lastSeenAt', type: 'date' },
    { name: 'signedOutAt', type: 'date' },
    { name: 'endReason', type: 'select', options: [{ label: 'Signed out', value: 'signout' }, { label: 'Replaced by another device', value: 'replaced' }, { label: 'Signed out by the team', value: 'team' }, { label: 'Signed out from the main phone', value: 'removed' }, { label: 'The main phone signed out', value: 'main' }] },
  ],
}
