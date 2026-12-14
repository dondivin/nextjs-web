import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'
import { mediaReadWhere } from '../../chat/media-policy'
import { encryptedField } from '../../chat/crypto'

/**
 * Videos and documents sent in the chat (not end-to-end encrypted rooms: those use `chat-files`).
 * Same privacy as chat pictures: the file URL checks the message's room. Created by the chat API only (`video`, `doc`).
 * Limits: a video at most 2 minutes and 64 MB, a document at most 50 MB (src/chat/attachments.ts).
 */
export const ATTACHMENT_MIME = {
  video: ['video/mp4', 'video/quicktime', 'video/webm', 'video/3gpp'],
  doc: [
    'application/pdf', 'text/plain', 'text/csv', 'application/rtf', 'text/rtf',
    'application/msword', 'application/vnd.ms-excel', 'application/vnd.ms-powerpoint',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'application/vnd.oasis.opendocument.text', 'application/vnd.oasis.opendocument.spreadsheet', 'application/vnd.oasis.opendocument.presentation',
    'application/zip', 'application/x-zip-compressed',   // (office files are zip inside: some are detected so)
    'application/x-cfb',                                 // (older office files: detected as compound files)
  ],
}

export const ChatAttachments: CollectionConfig = {
  slug: 'chat-attachments',
  labels: { singular: 'Video or document', plural: 'Videos and documents' },
  admin: { group: 'Chat', defaultColumns: ['filename', 'kind', 'room', 'filesize', 'createdAt'] },
  defaultSort: '-createdAt',
  access: {
    read: async ({ req }) => mediaReadWhere(req.payload, req.user as { collection?: string; id?: string | number } | null, hasRole(req.user as never, 'moderator')),
    create: () => false,
    update: ({ req }) => hasRole(req.user as never, 'moderator'),
    delete: ({ req }) => hasRole(req.user as never, 'moderator'),
  },
  upload: { mimeTypes: [...ATTACHMENT_MIME.video, ...ATTACHMENT_MIME.doc] },
  fields: [
    { name: 'room', type: 'text', required: true, index: true },
    { name: 'kind', type: 'select', required: true, options: ['video', 'doc'] },
    { name: 'name', type: 'text', hooks: encryptedField((d) => d.room as string) as never, admin: { description: 'The file name the sender gave (documents)' } },
    { name: 'duration', type: 'number', admin: { description: 'Seconds (videos)' } },
    { name: 'width', type: 'number' },
    { name: 'height', type: 'number' },
    { name: 'thumb', type: 'text', admin: { description: 'Small preview picture (data URL, videos)' } },
    { name: 'sha256', type: 'text', admin: { description: 'SHA-256 of the file (hex)' } },
  ],
}
