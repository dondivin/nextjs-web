import type { CollectionConfig } from 'payload'

/**
 * Devices that asked for notifications of new messages (Web Push, or the mobile app's native push): one row per browser / phone. Written and read only
 * by the server (src/chat/push.ts); a row is removed when the person turns notifications off, signs out on that device,
 * or the browser tells us the subscription is gone.
 */
export const PushSubscriptions: CollectionConfig = {
  slug: 'push-subscriptions',
  admin: { hidden: true },
  access: { read: () => false, create: () => false, update: () => false, delete: () => false },
  fields: [
    { name: 'kind', type: 'select', required: true, index: true, options: [{ label: 'Member', value: 'member' }, { label: 'Team', value: 'staff' }] },
    { name: 'uid', type: 'text', required: true, index: true },
    // web = a browser (Web Push); expo / fcm / apns = the mobile app (test = development only, PUSH_TEST=on) (src/chat/push-native.ts). Older rows have none: web.
    { name: 'channel', type: 'select', defaultValue: 'web', options: ['web', 'expo', 'fcm', 'apns', 'test'].map((v) => ({ label: v, value: v })) },
    // the device's key: the browser's push address, or "<channel>:<token>" for a phone (so one row per device either way)
    { name: 'endpoint', type: 'text', required: true, unique: true, index: true },
    { name: 'p256dh', type: 'text' },   // browsers only
    { name: 'auth', type: 'text' },     // browsers only
    { name: 'token', type: 'text' },    // phones only: the device token from Expo / Firebase / Apple
    // iPhones only: the PushKit (VoIP) token that rings the phone for a call when the app is closed (CallKit); separate from `token`
    { name: 'voip', type: 'text' },
    { name: 'platform', type: 'select', options: [{ label: 'iOS', value: 'ios' }, { label: 'Android', value: 'android' }] },
    // Android: the app draws message notifications itself (with a Reply button), so they are sent to it as data only
    { name: 'draws', type: 'checkbox' },
    // ... and the others about people (chat requests, invitations), with the person's picture (app 1.0.9)
    { name: 'notes', type: 'checkbox' },
    { name: 'locale', type: 'text' },
    { name: 'device', type: 'text' },   // members: the device it belongs to (member-devices), so signing one out stops only its own
  ],
}
