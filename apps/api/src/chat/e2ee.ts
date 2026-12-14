/*
 * End-to-end encryption for private chats and encrypted private groups (Signal-style: X3DH + Double Ratchet between two
 * members, Sender Keys inside a group). The phones do all the cryptography; the server:
 *  - keeps each member's public identity (one device per account: src/chat/auth.ts) and their one-time pre-keys, and hands
 *    out a bundle (identity + signed pre-key + one pre-key, used once) to someone allowed to write to them;
 *  - stores and relays sealed messages it cannot open: `send` with `cipher` instead of `text`, and member-to-member boxes
 *    outside any chat (`inbox-send`: a group's sender key for each member, session resets);
 *  - stores encrypted attachments as opaque files (`file`: the key travels inside the sealed message).
 * Who may fetch keys / send boxes: the two members of an accepted private chat, or two members of the same encrypted group.
 * A new device (sign-in elsewhere) drops the old identity: contacts get a `keyChanged` event and should show "security
 * code changed".
 *
 * Moderation: the team can't read these messages. A report of an encrypted message carries the text as the reporter's
 * phone shows it (`report` with `plain`), marked as such.
 */
import type { Payload } from 'payload'
import { createHash, randomBytes } from 'crypto'
import { broadcast, toUid } from './hub'
import { logChange } from './sync'
import { findPair, pmRoom, relationsOf } from './pm'
import { groupIdOf, groupRoom, memberUids, roomAccess } from './groups'
import { isObjectId } from './data'
import { ChatError, createMessage, prepareSend, type Ctx } from './service'
import { storyReach } from './stories'

type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')
const B64 = /^[A-Za-z0-9+/_-]+={0,2}$/
/** a base64 key of `min`–`max` bytes */
function key(v: unknown, min = 32, max = 64): string | null {
  const s = typeof v === 'string' ? v.trim() : ''
  if (!s || !B64.test(s)) return null
  const n = Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64').length
  return n >= min && n <= max ? s : null
}
const int = (v: unknown, lo: number, hi: number) => { const n = Math.floor(Number(v)); return Number.isFinite(n) && n >= lo && n <= hi ? n : null }

export const PREKEYS_MAX = 200       // one-time pre-keys kept per member
const PREKEYS_LOW = 10               // fewer left → the owner is asked for more (`keysLow`)
const UPLOAD_BATCH = 100             // pre-keys per upload
const CIPHER_MAX = 96 * 1024         // a sealed message (base64)
const BOX_MAX = 64 * 1024            // an inbox box (base64)
const MB = 1024 * 1024
/** an encrypted attachment, by kind (the plain limit + 1 MB for the encryption's padding and header) */
export const FILE_MAX: Record<string, number> = { image: 17 * MB, voice: 17 * MB, video: 65 * MB, doc: 51 * MB }
export const FILE_KINDS = Object.keys(FILE_MAX)
/** the file's SHA-256 (hex): checked against the one the phone sends, stored, handed back so receivers can check it too */
export const sha256Of = (data: Buffer) => createHash('sha256').update(data).digest('hex')
export function checkSum(data: Buffer, claimed: unknown) {
  const sum = sha256Of(data), c = typeof claimed === 'string' ? claimed.trim().toLowerCase() : ''
  if (c && (!/^[a-f0-9]{64}$/.test(c) || c !== sum)) return null
  return sum
}
export const E2EE_GROUP_MAX = 200    // members of an encrypted group (each sender key goes to everyone)

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const raw = (payload: Payload, slug: string): any => (payload.db as any).collections[slug]

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return ctx.viewer.uid
}

/** The device signing these keys must be the account's device now (its session). */
async function myDevice(ctx: Ctx, uid: string) {
  const res = await ctx.payload.find({ collection: 'member-devices', where: { and: [{ member: { equals: uid } }, { active: { equals: true } }, ...(ctx.sid ? [{ sid: { equals: ctx.sid } }] : [])] }, limit: 1, depth: 0, overrideAccess: true })
  const d = res.docs[0]
  if (!d) throw new ChatError(ctx.t('e2ee.err.device'), 403)
  return d.deviceId
}

/** May `me` write sealed things to `other`? An accepted private chat, or both in an encrypted group (`room`). */
async function mayReach(ctx: Ctx, me: string, other: string, room?: string) {
  if (me === other) return true
  // a sealed story: its author and its audience (contacts or chosen people) may exchange the story key
  if (room?.startsWith('story:')) return storyReach(ctx.payload, me, other, room.slice(6))
  const gid = room ? groupIdOf(room) : null
  if (gid) {
    const r = await ctx.payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, select: { e2ee: true, active: true } })
    if (!r?.e2ee || r.active === false) return false
    const members = new Set(await memberUids(ctx.payload, gid))
    return members.has(me) && members.has(other)
  }
  const pair = await findPair(ctx.payload, me, other)
  return !!pair && pair.status === 'accepted'
}

/* ---------- keys ---------- */

/** Publish my identity, signed pre-key and a batch of one-time pre-keys (from the device signed in). */
export async function keysUpload(ctx: Ctx, b: Body) {
  const uid = needMember(ctx)
  const deviceId = await myDevice(ctx, uid)
  const p = ctx.payload
  const spk = (b.signedPreKey && typeof b.signedPreKey === 'object' ? b.signedPreKey : null) as Body | null
  const identityKey = b.identityKey === undefined ? undefined : key(b.identityKey, 32, 33)
  const registrationId = b.registrationId === undefined ? undefined : int(b.registrationId, 1, 16380)
  const signed = spk ? { keyId: int(spk.keyId, 0, 0xffffff), publicKey: key(spk.publicKey, 32, 33), signature: key(spk.signature, 64, 64) } : undefined
  if (identityKey === null || registrationId === null || (signed && (signed.keyId === null || !signed.publicKey || !signed.signature))) throw new ChatError(ctx.t('e2ee.err.keys'))
  const list = Array.isArray(b.preKeys) ? b.preKeys.slice(0, UPLOAD_BATCH + 1) : []
  if (list.length > UPLOAD_BATCH) throw new ChatError(ctx.t('e2ee.err.keys'))
  const preKeys = list.map((k) => ({ keyId: int((k as Body)?.keyId, 0, 0xffffff), publicKey: key((k as Body)?.publicKey, 32, 33) }))
  if (preKeys.some((k) => k.keyId === null || !k.publicKey)) throw new ChatError(ctx.t('e2ee.err.keys'))

  const had = await p.find({ collection: 'e2ee-identities', where: { member: { equals: uid } }, limit: 1, depth: 0, overrideAccess: true })
  const cur = had.docs[0]
  if (!cur && (!identityKey || !registrationId || !signed)) throw new ChatError(ctx.t('e2ee.err.keys'))
  const changed = !!cur && !!identityKey && (cur.identityKey !== identityKey || cur.deviceId !== deviceId)
  if (!cur) {
    await p.create({ collection: 'e2ee-identities', overrideAccess: true, data: { member: uid, deviceId, registrationId: registrationId as number, identityKey: identityKey as string, signedPreKey: signed as { keyId: number; publicKey: string; signature: string }, changedAt: new Date().toISOString() } })
  } else {
    const data: Record<string, unknown> = { deviceId }
    if (identityKey) data.identityKey = identityKey
    if (registrationId) data.registrationId = registrationId
    if (signed) data.signedPreKey = signed
    if (changed) data.changedAt = new Date().toISOString()
    await p.update({ collection: 'e2ee-identities', id: cur.id, overrideAccess: true, data })
  }
  // a new identity: the old pre-keys belong to the old one
  if (changed) await p.delete({ collection: 'e2ee-prekeys', where: { member: { equals: uid } }, overrideAccess: true })
  if (preKeys.length) {
    const have = await p.count({ collection: 'e2ee-prekeys', where: { member: { equals: uid } }, overrideAccess: true })
    const room = Math.max(0, PREKEYS_MAX - have.totalDocs)
    const now = new Date()
    // (Mongoose casts the member id as Payload stores it; a key id sent twice is skipped by the unique index)
    if (room) await raw(p, 'e2ee-prekeys').insertMany(preKeys.slice(0, room).map((k) => ({ member: uid, deviceId, keyId: k.keyId, publicKey: k.publicKey, createdAt: now, updatedAt: now })), { ordered: false }).catch((e: { code?: number; writeErrors?: unknown }) => { if (e.code !== 11000 && !e.writeErrors) throw e })
  }
  if (changed || !cur) await keyChanged(p, uid)
  return keysCount(ctx)
}

/** How many one-time pre-keys the server still holds for me (upload more under 10). */
export async function keysCount(ctx: Ctx) {
  const uid = needMember(ctx)
  const id = await ctx.payload.find({ collection: 'e2ee-identities', where: { member: { equals: uid } }, limit: 1, depth: 0, overrideAccess: true })
  const n = await ctx.payload.count({ collection: 'e2ee-prekeys', where: { member: { equals: uid } }, overrideAccess: true })
  return { identity: !!id.docs[0], preKeys: n.totalDocs, signedPreKeyId: (id.docs[0]?.signedPreKey as { keyId?: number } | undefined)?.keyId ?? null, max: PREKEYS_MAX }
}

/**
 * Bundles to start sessions: `uid` (one) or `uids` (up to 50, e.g. a group's members) with `room` for a group. Each
 * bundle uses up one of that member's pre-keys (none left: `preKey: null`, still valid). Members without keys yet are
 * listed in `missing` (they use an app without encryption: send them nothing sealed).
 */
export async function keysGet(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const room = str(b.room, 40) || undefined
  const want = [...new Set((Array.isArray(b.uids) ? b.uids : [b.uid]).map((u) => str(u, 40)).filter(isObjectId))].slice(0, 50)
  if (!want.length) throw new ChatError(ctx.t('e2ee.err.keys'))
  const bundles: Record<string, unknown>[] = [], missing: string[] = []
  for (const uid of want) {
    if (!(await mayReach(ctx, me, uid, room))) throw new ChatError(ctx.t('e2ee.err.notAllowed'), 403)
    const id = await ctx.payload.find({ collection: 'e2ee-identities', where: { member: { equals: uid } }, limit: 1, depth: 0, overrideAccess: true })
    const ident = id.docs[0]
    if (!ident) { missing.push(uid); continue }
    // one pre-key, taken atomically (two people starting a session at once never get the same one)
    const pre = uid === me ? null : await raw(ctx.payload, 'e2ee-prekeys').findOneAndDelete({ member: uid }, { sort: { createdAt: 1 } }).lean()
    bundles.push({
      uid, deviceId: ident.deviceId, registrationId: ident.registrationId, identityKey: ident.identityKey, signedPreKey: ident.signedPreKey,
      preKey: pre && pre.publicKey ? { keyId: pre.keyId, publicKey: pre.publicKey } : null,
      changedAt: ident.changedAt ? Date.parse(ident.changedAt) : null,
    })
    if (pre) {
      const left = await ctx.payload.count({ collection: 'e2ee-prekeys', where: { member: { equals: uid } }, overrideAccess: true })
      if (left.totalDocs < PREKEYS_LOW) broadcast({ type: 'keysLow', count: left.totalDocs }, toUid(uid))
    }
  }
  return { bundles, missing }
}

/** Someone's identity changed (new device): tell their contacts and encrypted groups (live + sync). */
async function keyChanged(payload: Payload, uid: string) {
  const rels = await relationsOf(payload, uid)
  const uids = rels.filter((r) => r.status === 'accepted').map((r) => r.uid)
  if (uids.length) broadcast({ type: 'keyChanged', uid }, { uids })
  await logChange(payload, 'k:' + uid, 'keys', uid)   // (contacts read k:<uid>: src/chat/sync.ts)
}

/** Sign-in on another device: the old identity and its pre-keys go. */
export async function dropIdentity(payload: Payload, uid: string) {
  const had = await payload.count({ collection: 'e2ee-identities', where: { member: { equals: uid } }, overrideAccess: true })
  await payload.delete({ collection: 'e2ee-identities', where: { member: { equals: uid } }, overrideAccess: true })
  await payload.delete({ collection: 'e2ee-prekeys', where: { member: { equals: uid } }, overrideAccess: true })
  if (had.totalDocs) await keyChanged(payload, uid)
}

/* ---------- boxes between members (outside any chat) ---------- */

/** Leave a sealed box for another member: kind senderkey (a group's sender key: `room` = g:<id>) · session · other. */
export async function inboxSend(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const to = str(b.to, 40), room = str(b.room, 40) || undefined, body = str(b.body, BOX_MAX + 1)
  const kind = b.kind === 'senderkey' || b.kind === 'session' || b.kind === 'story' ? b.kind : 'other'
  if (!isObjectId(to) || to === me || !body || body.length > BOX_MAX || !B64.test(body)) throw new ChatError(ctx.t('e2ee.err.box'))
  if (kind === 'senderkey' && !groupIdOf(room || '')) throw new ChatError(ctx.t('e2ee.err.box'))
  if ((kind === 'story') !== !!room?.startsWith('story:')) throw new ChatError(ctx.t('e2ee.err.box'))   // a story key goes with room "story:<id>" 
  if (!(await mayReach(ctx, me, to, room))) throw new ChatError(ctx.t('e2ee.err.notAllowed'), 403)
  const doc = await ctx.payload.create({ collection: 'e2ee-inbox', overrideAccess: true, data: { to, from: me, kind, room, body } })
  broadcast({ type: 'e2eeInbox', id: String(doc.id), from: me, kind, room: room || null }, toUid(to))
  await logChange(ctx.payload, 'u:' + to, 'inbox', String(doc.id))
  return { id: String(doc.id) }
}

/** My boxes, oldest first (up to 200): take them, then `inbox-ack` them. */
export async function inbox(ctx: Ctx) {
  const me = needMember(ctx)
  const res = await ctx.payload.find({ collection: 'e2ee-inbox', where: { to: { equals: me } }, sort: 'createdAt', limit: 200, depth: 0, overrideAccess: true })
  return { items: res.docs.map((d) => ({ id: String(d.id), from: relId(d.from), kind: d.kind, room: d.room || null, body: d.body, at: Date.parse(d.createdAt) })), more: res.hasNextPage }
}

/** Boxes taken: they go. */
export async function inboxAck(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const ids = (Array.isArray(b.ids) ? b.ids : []).map((x) => str(x, 40)).filter(isObjectId).slice(0, 200)
  if (ids.length) await ctx.payload.delete({ collection: 'e2ee-inbox', where: { and: [{ to: { equals: me } }, { id: { in: ids } }] }, overrideAccess: true })
  return { removed: ids.length }
}

/** Unclaimed boxes go after 30 days; uploaded files never attached to a message go after a day. */
export async function e2eeIndexes(payload: Payload) {
  try {
    await raw(payload, 'e2ee-inbox').collection.createIndex({ createdAt: 1 }, { expireAfterSeconds: 30 * 86400, name: 'created_ttl' })
    await raw(payload, 'e2ee-prekeys').collection.createIndex({ member: 1, keyId: 1 }, { unique: true, name: 'member_key' })
  } catch (e) {
    payload.logger.warn({ err: e, msg: '[e2ee] indexes not made' })
  }
}

/* ---------- sealed messages and files ---------- */

/** Where a sealed message / file may go: an accepted private chat (`pmTo`) or an encrypted group (`room`). */
async function sealedTarget(ctx: Ctx, b: Body) {
  if (b.pmTo) return
  const gid = groupIdOf(str(b.room, 40))
  if (!gid) throw new ChatError(ctx.t('e2ee.err.where'), 400)
  const r = await ctx.payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, select: { e2ee: true } })
  if (!r?.e2ee) throw new ChatError(ctx.t('e2ee.err.where'), 400)
}

export type Cipher = { v: 1; t: 'pre' | 'msg' | 'skm'; b: string; d?: string }
export function cipherOf(ctx: Ctx, v: unknown): Cipher {
  const c = (v && typeof v === 'object' ? v : {}) as Body
  const t = c.t === 'pre' || c.t === 'msg' || c.t === 'skm' ? c.t : null
  const body = typeof c.b === 'string' ? c.b : ''
  if (c.v !== 1 || !t || !body || body.length > CIPHER_MAX || !B64.test(body)) throw new ChatError(ctx.t('e2ee.err.cipher'))
  return { v: 1, t, b: body }
}

/** `send` with `cipher` (and optionally `file`, an encrypted attachment uploaded with `file`). */
export async function sendSealed(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  await sealedTarget(ctx, b)
  const cipher = cipherOf(ctx, b.cipher)
  cipher.d = await myDevice(ctx, me)
  const p = await prepareSend(ctx, b, '', { sealed: true })
  let file: string | undefined
  if (b.file !== undefined) {
    const id = str(b.file, 40)
    const f = isObjectId(id) ? await ctx.payload.findByID({ collection: 'chat-files', id, depth: 0, overrideAccess: true, disableErrors: true }) : null
    if (!f || relId(f.owner) !== me || f.room !== p.room) throw new ChatError(ctx.t('e2ee.err.file'), 400)
    file = id
    await ctx.payload.update({ collection: 'chat-files', id, overrideAccess: true, data: { used: true } })
  }
  return createMessage(ctx, b, p, '', undefined, undefined, { cipher, file })
}

/** An encrypted attachment (multipart: file, and pmTo or room). Answers its id, to put in `send` with the cipher. */
export async function uploadSealedFile(ctx: Ctx, form: FormData) {
  const me = needMember(ctx)
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  await sealedTarget(ctx, b)
  const pmTo = str(b.pmTo, 40)
  let room: string
  if (pmTo) {
    if (!isObjectId(pmTo) || !(await mayReach(ctx, me, pmTo))) throw new ChatError(ctx.t('pm.err.notAccepted'), 403)
    room = pmRoom(me, pmTo)
  } else {
    const gid = groupIdOf(str(b.room, 40)) as string
    const acc = await roomAccess(ctx.payload, ctx.viewer, gid)
    if (!acc?.canPost) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
    room = groupRoom(gid)
  }
  const file = form.get('file')
  if (!(file instanceof File) || !file.size) throw new ChatError(ctx.t('e2ee.err.file'))
  const kind = FILE_KINDS.includes(str(b.kind, 10)) ? str(b.kind, 10) : 'doc'
  if (file.size > FILE_MAX[kind]) throw new ChatError(ctx.t('e2ee.err.fileTooBig', { n: Math.floor(FILE_MAX[kind] / MB) - 1 }))
  const data = Buffer.from(await file.arrayBuffer())
  const sha256 = checkSum(data, b.sha256)
  if (!sha256) throw new ChatError(ctx.t('chat.err.checksum'))
  const doc = await ctx.payload.create({
    collection: 'chat-files', overrideAccess: true,
    data: { room, owner: me, used: false, kind: kind as 'doc', sha256 },
    file: { data, mimetype: 'application/octet-stream', name: `f-${randomBytes(12).toString('hex')}.bin`, size: data.length },
  })
  return { id: String(doc.id), url: doc.url || null, size: data.length, kind, sha256 }
}

/** Uploaded but never sent within a day: removed (called by the clean-up timer). */
export async function dropUnusedFiles(payload: Payload) {
  const old = await payload.find({ collection: 'chat-files', where: { and: [{ used: { not_equals: true } }, { createdAt: { less_than: new Date(Date.now() - 86400e3).toISOString() } }] }, limit: 200, depth: 0, overrideAccess: true })
  for (const f of old.docs) await payload.delete({ collection: 'chat-files', id: f.id, overrideAccess: true }).catch(() => {})
  return old.docs.length
}

/** a 'pm:' / encrypted 'g:' message can only be changed with a new cipher (edit) */
export const isSealed = (doc: { cipher?: unknown }) => !!doc.cipher && typeof doc.cipher === 'object'
