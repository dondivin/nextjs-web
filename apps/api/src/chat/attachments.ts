/*
 * Videos and documents in the chat (rooms that are not end-to-end encrypted; sealed rooms send them as an encrypted
 * `file` with kind video / doc: src/chat/e2ee.ts).
 *  - video (multipart): file (MP4 / MOV / WebM, ≤ 64 MB), duration (s, ≤ 120: the phone measures it; the size limit
 *    bounds what a wrong claim could cost), width, height, thumb (a small picture of the first frame, optional), text
 *    (caption), sha256 (optional, checked);
 *  - doc (multipart): file (PDF, office, text, CSV, ODF, RTF; ≤ 50 MB), name (shown), text (caption), sha256 (optional).
 * Who may send: the same rule as pictures (the team; a member's chat with the team; private chats when Chat settings →
 * Private chats → Pictures is on; shared rooms with the role right "Send pictures & voice messages"); a room whose media
 * rule is "none" takes none.
 */
import { createHash, randomBytes } from 'crypto'
import sharp from 'sharp'
import { ATTACHMENT_MIME } from '../collections/chat/ChatAttachments'
import { chatConfig } from './data'
import { mediaPolicy, roomMedia } from './media-policy'
import { ChatError, createMessage, prepareSend, type Ctx } from './service'

type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const MB = 1024 * 1024
export const VIDEO_MAX = 64 * MB
export const VIDEO_SECONDS = 120
export const DOC_MAX = 50 * MB
const EXT: Record<string, string> = {
  'video/mp4': 'mp4', 'video/quicktime': 'mov', 'video/webm': 'webm', 'video/3gpp': '3gp',
  'application/pdf': 'pdf', 'text/plain': 'txt', 'text/csv': 'csv', 'application/rtf': 'rtf', 'text/rtf': 'rtf',
  'application/msword': 'doc', 'application/vnd.ms-excel': 'xls', 'application/vnd.ms-powerpoint': 'ppt',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'pptx',
  'application/vnd.oasis.opendocument.text': 'odt', 'application/vnd.oasis.opendocument.spreadsheet': 'ods', 'application/vnd.oasis.opendocument.presentation': 'odp',
}
/** a file name safe to show: no path, no control characters, at most 120 characters */
export function cleanName(v: unknown) {
  const s = str(v, 400).split(/[\\/]/).pop() || ''
  // eslint-disable-next-line no-control-regex
  return s.replace(/[\u0000-\u001f\u007f‪-‮⁦-⁩]/g, '').trim().slice(0, 120)
}
/**
 * Do the file's first bytes match its type? (Payload's own check misses some: a text file sent as "application/pdf"
 * passes it.) Office / OpenDocument files are zip or compound files; text types must contain no NUL byte.
 */
export function looksLike(type: string, d: Buffer) {
  const at = (sig: number[], off = 0) => sig.every((b, i) => d[off + i] === b)
  const zip = at([0x50, 0x4b, 0x03, 0x04]), cfb = at([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1])
  switch (type) {
    case 'video/mp4': case 'video/quicktime': case 'video/3gpp':
      return d.length > 12 && (d.toString('latin1', 4, 8) === 'ftyp' || ['moov', 'mdat', 'wide', 'free'].includes(d.toString('latin1', 4, 8)))
    case 'video/webm': return at([0x1a, 0x45, 0xdf, 0xa3])
    case 'application/pdf': return d.subarray(0, 1024).includes('%PDF-')
    case 'application/msword': case 'application/vnd.ms-excel': case 'application/vnd.ms-powerpoint': return cfb
    case 'application/rtf': case 'text/rtf': return d.toString('latin1', 0, 5) === '{\\rtf'
    case 'text/plain': case 'text/csv': return !d.subarray(0, 64 * 1024).includes(0)
    default: return zip   // docx / xlsx / pptx / odt / ods / odp
  }
}
const sha256 = (data: Buffer) => createHash('sha256').update(data).digest('hex')

/** the same rule as pictures (src/chat/service.ts sendImage) */
async function mayAttach(ctx: Ctx, room: string) {
  if (ctx.viewer.kind !== 'staff' && room !== 'dm:' + ctx.viewer.uid) {
    const ok = room.startsWith('pm:') ? (await chatConfig(ctx.payload)).pmPictures : ctx.perms.sendPictures
    if (!ok) throw new ChatError(ctx.t(room.startsWith('pm:') ? 'chat.err.pmPicturesOff' : 'chat.err.imagesDmOnly'), 403)
  }
  if (roomMedia(await mediaPolicy(ctx.payload), room)?.view === 'none') throw new ChatError(ctx.t('chat.err.mediaOff'), 403)
}

async function bytesOf(ctx: Ctx, form: FormData, b: Body, max: number, tooBig: string) {
  const file = form.get('file')
  if (!(file instanceof File) || !file.size) throw new ChatError(ctx.t('chat.err.attachment'))
  if (file.size > max) throw new ChatError(ctx.t(tooBig))
  const data = Buffer.from(await file.arrayBuffer())
  const sum = sha256(data), claimed = str(b.sha256, 80).trim().toLowerCase()
  if (claimed && claimed !== sum) throw new ChatError(ctx.t('chat.err.checksum'))
  return { file, data, sum, type: String(file.type || '').split(';')[0].trim().toLowerCase() }
}

/** a small preview of the video's first frame (≤ 1 MB in, ~2 KB out), or '' */
async function thumbOf(form: FormData) {
  const t = form.get('thumb')
  if (!(t instanceof File) || !t.size || t.size > MB) return ''
  try {
    const small = await sharp(Buffer.from(await t.arrayBuffer()), { limitInputPixels: 20_000_000, animated: false }).rotate().resize(64, 64, { fit: 'inside' }).webp({ quality: 50 }).toBuffer()
    return 'data:image/webp;base64,' + small.toString('base64')
  } catch { return '' }
}

/** stored; a file whose contents don't match its type (Payload checks them) gets the type error, not a generic one */
async function store(ctx: Ctx, typeError: string, args: { data: Record<string, unknown>; file: { data: Buffer; mimetype: string; name: string; size: number } }) {
  try {
    return await ctx.payload.create({ collection: 'chat-attachments', overrideAccess: true, data: args.data as never, file: args.file })
  } catch (e) {
    if ((e as { name?: string }).name === 'ValidationError') throw new ChatError(ctx.t(typeError))
    throw e
  }
}

export async function sendVideo(ctx: Ctx, form: FormData) {
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  const text = str(b.text, 5000).trim()
  const p = await prepareSend(ctx, b, text)
  await mayAttach(ctx, p.room)
  const { data, sum, type } = await bytesOf(ctx, form, b, VIDEO_MAX, 'chat.err.videoTooBig')
  if (!ATTACHMENT_MIME.video.includes(type) || !looksLike(type, data)) throw new ChatError(ctx.t('chat.err.videoType'))
  const dur = Number(b.duration)
  if (!Number.isFinite(dur) || dur <= 0) throw new ChatError(ctx.t('chat.err.attachment'))
  if (dur > VIDEO_SECONDS + 1) throw new ChatError(ctx.t('chat.err.videoTooLong'))
  const dim = (v: unknown) => Math.max(0, Math.min(10000, Math.round(Number(v) || 0)))
  const att = await store(ctx, 'chat.err.videoType', {
    data: { room: p.room, kind: 'video', duration: Math.round(dur * 10) / 10, width: dim(b.width), height: dim(b.height), thumb: (await thumbOf(form)) || undefined, sha256: sum },
    file: { data, mimetype: type, name: `video-${randomBytes(12).toString('hex')}.${EXT[type] || 'mp4'}`, size: data.length },
  })
  return createMessage(ctx, b, p, text, undefined, undefined, { attachment: String(att.id), kind: 'video', ...(form.get('fwd') === 'true' ? { forwarded: true } : {}) })
}

export async function sendDoc(ctx: Ctx, form: FormData) {
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  const text = str(b.text, 5000).trim()
  const p = await prepareSend(ctx, b, text)
  await mayAttach(ctx, p.room)
  const { file, data, sum, type } = await bytesOf(ctx, form, b, DOC_MAX, 'chat.err.docTooBig')
  if (!ATTACHMENT_MIME.doc.includes(type) || !EXT[type] || !looksLike(type, data)) throw new ChatError(ctx.t('chat.err.docType'))
  const name = cleanName(b.name) || cleanName(file.name) || 'document.' + (EXT[type] || 'bin')
  const att = await store(ctx, 'chat.err.docType', {
    data: { room: p.room, kind: 'doc', name, sha256: sum },
    file: { data, mimetype: type, name: `doc-${randomBytes(12).toString('hex')}.${EXT[type] || 'bin'}`, size: data.length },
  })
  return createMessage(ctx, b, p, text, undefined, undefined, { attachment: String(att.id), kind: 'doc', ...(form.get('fwd') === 'true' ? { forwarded: true } : {}) })
}
