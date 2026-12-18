import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'
import { opaque } from './E2ee'

/*
 * Stories (src/chat/stories.ts): a photo, a short video or a line of text on colours, seen by the member's contacts (or
 * contacts except some, everyone, or chosen people) for 6–48 hours. After that the story and its file go.
 * Stories for contacts / chosen people may be end-to-end encrypted (`sealed`): the phone encrypts the file and the text
 * with a story key it sends to each viewer itself; the server keeps an opaque file (`story-files`) and the sealed text.
 */
const team = ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'moderator')

export const Stories: CollectionConfig = {
  slug: 'stories',
  labels: { singular: 'Story', plural: 'Stories' },
  admin: { group: 'Chat', defaultColumns: ['author', 'kind', 'audience', 'views', 'expiresAt', 'createdAt'] },
  defaultSort: '-createdAt',
  access: { read: team, create: () => false, update: team, delete: team },
  fields: [
    { name: 'author', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'kind', type: 'select', required: true, options: ['photo', 'video', 'text'].map((v) => ({ label: v, value: v })) },
    { name: 'media', type: 'upload', relationTo: 'story-media' },
    { name: 'sealed', type: 'checkbox', defaultValue: false, index: true, admin: { readOnly: true, description: 'End-to-end encrypted: the team can\'t see it' } },
    { name: 'cipher', type: 'json', admin: { readOnly: true, description: 'Encrypted text / caption { v, b } (sealed stories)' } },
    { name: 'file', type: 'upload', relationTo: 'story-files', admin: { description: 'The encrypted photo / video (sealed stories)' } },
    { name: 'thumbFile', type: 'upload', relationTo: 'story-files', admin: { description: 'The encrypted small picture of a video (sealed stories)' } },
    { name: 'overlayFile', type: 'upload', relationTo: 'story-files', admin: { description: 'What was drawn and written on a video, encrypted (sealed stories)' } },
    { name: 'thumb', type: 'upload', relationTo: 'story-media', admin: { description: 'Small picture of a video (its first frame)' } },
    { name: 'text', type: 'textarea', maxLength: 700, admin: { description: 'The caption, or the text of a text story' } },
    { name: 'gradient', type: 'text', admin: { description: 'Background of a text story' } },
    {
      name: 'font', type: 'select', options: [{ label: 'Sans', value: 'sans' }, { label: 'Condensed', value: 'condensed' }, { label: 'Plex', value: 'plex' }],
      admin: { description: 'Font of a text story' },
    },
    { name: 'overlay', type: 'upload', relationTo: 'story-media', admin: { description: 'Drawings, text and stickers the author put on a video (a transparent picture shown over it)' } },
    { name: 'duration', type: 'number', admin: { description: 'Seconds (videos)' } },
    {
      name: 'audience', type: 'select', required: true, defaultValue: 'contacts',
      options: [{ label: 'My contacts', value: 'contacts' }, { label: 'My contacts except…', value: 'except' }, { label: 'Everyone', value: 'everyone' }, { label: 'Chosen people', value: 'selected' }],
    },
    { name: 'people', type: 'json', admin: { description: 'Member ids: who sees it ("chosen people") or who doesn\'t ("my contacts except…")' } },
    { name: 'replies', type: 'checkbox', defaultValue: true, admin: { description: 'Viewers can answer in a private chat' } },
    { name: 'views', type: 'number', defaultValue: 0 },
    { name: 'expiresAt', type: 'date', required: true, index: true },
    { name: 'removed', type: 'checkbox', defaultValue: false, index: true, admin: { description: 'Taken down (by its author or the team)' } },
  ],
}

/** Who saw a story (one row per viewer) and how they reacted. Goes with the story. */
export const StoryViews: CollectionConfig = {
  slug: 'story-views',
  admin: { hidden: true },
  access: { read: team, create: () => false, update: () => false, delete: () => false },
  fields: [
    { name: 'story', type: 'relationship', relationTo: 'stories', required: true, index: true },
    { name: 'viewer', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'reaction', type: 'text' },
  ],
}

/** Story photos and videos (and video thumbnails). Signed-in accounts can load them (the addresses are random). */
export const StoryMedia: CollectionConfig = {
  slug: 'story-media',
  labels: { singular: 'Story file', plural: 'Story files' },
  admin: { group: 'Chat', defaultColumns: ['filename', 'filesize', 'createdAt'] },
  access: {
    read: ({ req }) => !!req.user,
    create: () => false,
    update: () => false,
    delete: team,
  },
  upload: { mimeTypes: ['image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/quicktime', 'video/webm'] },
  fields: [
    { name: 'owner', type: 'relationship', relationTo: 'members', index: true },
  ],
}

/** Encrypted story files (sealed stories): opaque bytes, served as downloads. Signed-in accounts can load them (useless
 *  without the story key, which only the audience gets). `sha256` lets the phone check what it downloaded. */
export const StoryFiles: CollectionConfig = {
  slug: 'story-files',
  labels: { singular: 'Encrypted story file', plural: 'Encrypted story files' },
  admin: { group: 'Chat', defaultColumns: ['filename', 'filesize', 'createdAt'] },
  access: {
    read: ({ req }) => !!req.user,
    create: () => false,
    update: () => false,
    delete: team,
  },
  upload: { allowRestrictedFileTypes: true },
  hooks: { beforeChange: [opaque] },
  fields: [
    { name: 'owner', type: 'relationship', relationTo: 'members', index: true },
    { name: 'sha256', type: 'text', admin: { readOnly: true, description: 'SHA-256 of the encrypted bytes (hex)' } },
  ],
}
