import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'
import { encryptedField } from '../../chat/crypto'

const team = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')

/**
 * Earlier versions of edited messages: one row per edit, the text as it was before that edit (encrypted like the message;
 * for an end-to-end encrypted message, its earlier sealed form). Read through the chat API (`message-edits`) by the
 * people who can read the message; removed with the message.
 */
export const ChatMessageEdits: CollectionConfig = {
  slug: 'chat-message-edits',
  labels: { singular: 'Message edit', plural: 'Message edits' },
  admin: { group: 'Chat', hidden: true },
  access: { read: team, create: () => false, update: () => false, delete: team },
  fields: [
    { name: 'message', type: 'text', required: true, index: true },
    { name: 'room', type: 'text', required: true, index: true },
    { name: 'by', type: 'text', admin: { description: 'Chat id of who edited it' } },
    { name: 'text', type: 'textarea', hooks: encryptedField((d) => d.room as string) as never },
    { name: 'cipher', type: 'json' },
    { name: 'at', type: 'date', required: true, admin: { description: 'When that version was written' } },
  ],
}

/**
 * Link previews (title, description, small picture of a web page), fetched once by the server and kept a day, so the
 * people in a chat never load the page themselves (their address is not shown to the site).
 */
export const LinkPreviews: CollectionConfig = {
  slug: 'link-previews',
  admin: { group: 'Chat', hidden: true },
  access: { read: team, create: () => false, update: () => false, delete: team },
  fields: [
    { name: 'url', type: 'text', required: true, unique: true, index: true },
    { name: 'ok', type: 'checkbox', defaultValue: false, admin: { description: 'Unchecked: the page gave nothing to show' } },
    { name: 'data', type: 'json', admin: { description: '{ url, title, desc, site, image (small webp data URL) }' } },
    { name: 'fetchedAt', type: 'date', required: true, index: true },
  ],
}

/**
 * Messages of open rooms in another language, as Google gave them (src/chat/translate.ts): asked once per message and
 * language, encrypted like the message, gone with it or after a month.
 */
export const ChatTranslations: CollectionConfig = {
  slug: 'chat-translations',
  admin: { group: 'Chat', hidden: true },
  access: { read: team, create: () => false, update: () => false, delete: team },
  fields: [
    { name: 'slot', type: 'text', required: true, unique: true, index: true, admin: { description: '<message>:<language>' } },
    { name: 'message', type: 'text', required: true, index: true },
    { name: 'room', type: 'text', required: true },
    { name: 'version', type: 'text', required: true, admin: { description: 'When the message was written or last edited: another one is translated again' } },
    { name: 'from', type: 'text' },
    { name: 'text', type: 'textarea', hooks: encryptedField((d) => d.room as string) as never },
    { name: 'at', type: 'date', required: true, index: true },
  ],
}

/** Characters sent to Google each month (never what they said), for the monthly limit. */
export const TranslateUsage: CollectionConfig = {
  slug: 'translate-usage',
  admin: { group: 'Chat', hidden: true },
  access: { read: team, create: () => false, update: () => false, delete: () => false },
  fields: [
    { name: 'month', type: 'text', required: true, unique: true, index: true },
    { name: 'chars', type: 'number', defaultValue: 0 },
  ],
}
