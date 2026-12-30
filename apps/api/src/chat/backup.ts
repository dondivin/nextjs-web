/*
 * Encrypted chat backup. The phone encrypts its history (messages, keys of encrypted chats) with a key derived from a
 * backup password only the member knows, and uploads the result: the server stores bytes it cannot read. On a new phone,
 * `backup-info` says one exists, the phone downloads it from `url` (only its owner can) and opens it with the password.
 * `keyCheck` (made by the phone from the password) lets it tell a wrong password before downloading. One per account.
 */
import { randomBytes } from 'crypto'
import { deviceOfSid } from './devices'
import { checkSum } from './e2ee'
import { ChatError, type Ctx } from './service'

type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
export const BACKUP_MAX = 100 * 1024 * 1024

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return ctx.viewer.uid
}

async function mine(ctx: Ctx, uid: string) {
  const res = await ctx.payload.find({ collection: 'backups', where: { member: { equals: uid } }, limit: 1, depth: 0, overrideAccess: true, showHiddenFields: true })
  return res.docs[0] || null
}

/** Upload (multipart: file, keyCheck, meta (JSON, ≤ 4 KB), version). Replaces the one before, once the new one is stored. */
export async function backupPut(ctx: Ctx, form: FormData) {
  const uid = needMember(ctx)
  const file = form.get('file')
  if (!(file instanceof File) || !file.size) throw new ChatError(ctx.t('backup.err.file'))
  if (file.size > BACKUP_MAX) throw new ChatError(ctx.t('backup.err.tooBig', { mb: BACKUP_MAX / 1048576 }))
  const keyCheck = str(form.get('keyCheck'), 201)
  if (!keyCheck || keyCheck.length > 200) throw new ChatError(ctx.t('backup.err.file'))
  let meta: unknown = null
  const rawMeta = str(form.get('meta'), 4097)
  if (rawMeta) { if (rawMeta.length > 4096) throw new ChatError(ctx.t('backup.err.file')); try { meta = JSON.parse(rawMeta) } catch { throw new ChatError(ctx.t('backup.err.file')) } }
  const version = Math.max(1, Math.min(1000, Math.floor(Number(form.get('version')) || 1)))
  const dev = await deviceOfSid(ctx.payload, uid, ctx.sid)
  const data = Buffer.from(await file.arrayBuffer())
  const sha256 = checkSum(data, form.get('sha256'))
  if (!sha256) throw new ChatError(ctx.t('chat.err.checksum'))   // (before anything changes: a damaged upload never costs the old backup)
  const fields = { deviceId: dev?.deviceId, version, meta: meta as never, keyCheck, sha256 }
  const upload = { data, mimetype: 'application/octet-stream', name: `b-${randomBytes(12).toString('hex')}.bin`, size: data.length }
  const old = await mine(ctx, uid)
  if (!old) {
    const doc = await ctx.payload.create({ collection: 'backups', overrideAccess: true, data: { member: uid, ...fields }, file: upload })
    return { at: Date.parse(doc.updatedAt), size: data.length, sha256 }
  }
  // Replaced in place: the storage plugin deletes the old file only once the new one is stored. The record is written
  // before the file, so when storing fails it is put back as it was: it still points to the old backup.
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const raw = (ctx.payload.db as any).collections.backups
  const before = await raw.collection.findOne({ _id: (await raw.findById(old.id))._id })
  try {
    const doc = await ctx.payload.update({ collection: 'backups', id: old.id, overrideAccess: true, data: fields, file: upload })
    return { at: Date.parse(doc.updatedAt), size: data.length, sha256 }
  } catch (e) {
    await raw.collection.replaceOne({ _id: before._id }, before)
    throw e
  }
}

/** Is there a backup, and where to download it. */
export async function backupInfo(ctx: Ctx) {
  const uid = needMember(ctx)
  const b = await mine(ctx, uid)
  return { backup: b ? { url: b.url || null, size: b.filesize || 0, at: Date.parse(b.updatedAt), version: b.version || 1, meta: b.meta ?? null, keyCheck: b.keyCheck || null, sha256: b.sha256 || null } : null }
}

/** Delete it. */
export async function backupDelete(ctx: Ctx, _b: Body) {
  const uid = needMember(ctx)
  const b = await mine(ctx, uid)
  if (b) await ctx.payload.delete({ collection: 'backups', id: b.id, overrideAccess: true })
  return {}
}
