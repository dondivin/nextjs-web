/*
 * Sign-in with a one-time code: one main phone per account, and up to LINKED_MAX devices next to it that the main phone
 * approved (src/chat/devices.ts).
 *
 *   1. auth-start  { email, device }        → a code: shown on the device already signed in (if there is one), else by email
 *   2. auth-verify { id, token, code }      → next: 'done' (signed in) · 'password' (two-step password set) · 'name' (new account)
 *      … or { id, token, link }: the email also carries a sign-in link (<SITE_URL>/signin#<id>.<secret>). Tapped on the
 *      phone, Android App Links / iOS Universal Links open the app, which sends the secret instead of typing the code.
 *      The link works only together with the challenge's `token` (the device that asked), so opening it anywhere else
 *      signs nobody in.
 *   3. auth-password { id, token, password } / auth-name { id, token, name } → signed in
 * After a code shown on the main phone, `auth-devices` asks: both devices, or only the new one. Only the new one (always
 * so with a code from the email) signs the old one out at once (its session ends, it gets a `signedOut` event, its push
 * sign-ups and its encryption keys go). The `token` of a challenge is a secret only the asking device holds: every step
 * needs it, so a code read over someone's shoulder is useless elsewhere.
 *
 * The device already signed in gets the code as an `authCode` event and a notification, and lists open ones with
 * `auth-requests`; "It wasn't me" is `auth-deny`. A two-step password forgotten is removed 7 days after asking
 * (`auth-password-forgot`), unless the member stops it from their device (`two-step-reset-cancel`).
 *
 * Tokens without codes (like WhatsApp's registration, but with short tokens): the phone makes a key pair (P-256) when it
 * first asks for a code and sends the public half in `device.key`; it becomes the device's `publicKey` when the sign-in
 * ends. When a token has run out the phone signs `oc-renew:v1:<deviceId>:<ms>` with the private half (kept in the
 * keychain / keystore, never sent) and `session-renew` answers with a new token: no code, no screen. It stops working
 * when the device is no longer the account's device (signed out, replaced by another phone, account deleted).
 * `device-key-set` gives the key to a session that began before keys existed (only when the device has none).
 *
 * The old email + password sign-in (`login` / `signup`, the website) still works for accounts with no device signed in
 * and no two-step password; it counts as the device too.
 */
import { createCipheriv, createDecipheriv, createHash, createHmac, createPublicKey, randomBytes, randomInt, scrypt, timingSafeEqual, verify as verifySignature, type KeyObject } from 'crypto'
import { promisify } from 'util'
import { createLocalReq, getFieldsToSign, jwtSign, type Payload } from 'payload'
import { addSessionToUser } from 'payload/shared'
import type { AuthChallenge, Member, MemberDevice } from '../payload-types'
import { broadcast, dropUid, moveSid, toUid } from './hub'
import { isGradient, randomGradient } from '@oddsclub/shared/gradient'
import { mailReady, sendMail } from './mail'
import { mailHtml, paragraphs } from './mail-template'
import { pushToMember } from './push'
import { reviewCode, reviewNote } from './review'
import { dropIdentity } from './e2ee'
import { deviceOfSid, endDevice, endLinked, LINKED_MAX, linkedDevices, nextNumber, numberOf } from './devices'
import { autoJoin, ChatError, checkAbout, checkName, checkUsername, EMAIL_RE, type Ctx } from './service'
import { suggestUsername } from './username'
import { siteUrl } from '@oddsclub/shared/brand'

type Body = Record<string, unknown>
const CODE_TTL = 10 * 60e3          // a code works 10 minutes
const CODE_TRIES = 5                // wrong codes before the challenge ends
const RESEND_MS = 60e3              // wait between two sends
const MAX_SENDS = 5                 // sends per challenge
const PER_HOUR = 6                  // challenges per email per hour
const PW_TRIES = 10                 // wrong two-step passwords per challenge
const PW_LOCK_AFTER = 5             // wrong two-step passwords in a row → locked
const PW_LOCK_MS = 60 * 60e3        // … for an hour
const RESET_WAIT = 7 * 86400e3      // a forgotten two-step password goes after 7 days
const HISTORY = 20                  // devices listed

const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const sha = (s: string) => createHash('sha256').update(s).digest('hex')
const secret = () => process.env.PAYLOAD_SECRET || 'dev'
const codeHash = (id: string, code: string) => createHmac('sha256', secret()).update(id + ':' + code).digest('hex')
const same = (a: string, b: string) => { const x = Buffer.from(a), y = Buffer.from(b); return x.length === y.length && timingSafeEqual(x, y) }
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')
const now = () => new Date()

/* codes shown on the other device are kept sealed (AES-GCM, a key from the server secret), never in clear */
const boxKey = () => createHash('sha256').update('oc-otp:' + secret()).digest()
function seal(code: string, id: string) {
  const iv = randomBytes(12), c = createCipheriv('aes-256-gcm', boxKey(), iv)
  c.setAAD(Buffer.from(id))
  const ct = Buffer.concat([c.update(code, 'utf8'), c.final()])
  return [iv, c.getAuthTag(), ct].map((b) => b.toString('base64url')).join('.')
}
function unseal(box: string, id: string): string | null {
  try {
    const [iv, tag, ct] = box.split('.').map((p) => Buffer.from(p, 'base64url'))
    const d = createDecipheriv('aes-256-gcm', boxKey(), iv)
    d.setAAD(Buffer.from(id)); d.setAuthTag(tag)
    return Buffer.concat([d.update(ct), d.final()]).toString('utf8')
  } catch { return null }
}

/* two-step passwords: scrypt, "s1$<salt>$<hash>" */
const scryptAsync = promisify(scrypt) as (pw: string, salt: Buffer, len: number) => Promise<Buffer>
async function hashPassword(pw: string) {
  const salt = randomBytes(16)
  return 's1$' + salt.toString('base64url') + '$' + (await scryptAsync(pw, salt, 32)).toString('base64url')
}
async function checkPassword(pw: string, stored: string | null | undefined) {
  const [v, salt, hash] = String(stored || '').split('$')
  if (v !== 's1' || !salt || !hash) return false
  return same((await scryptAsync(pw, Buffer.from(salt, 'base64url'), 32)).toString('base64url'), hash)
}

const col = (payload: Payload, slug: string) => (payload.db as unknown as { collections: Record<string, { collection: { createIndex: (s: object, o: object) => Promise<unknown> } }> }).collections[slug]
/** At start: challenges go a day after they end; and whether the store reviewers' fixed code is on. */
export async function authIndexes(payload: Payload) {
  const note = reviewNote()
  if (note) payload.logger.warn(note)
  try { await col(payload, 'auth-challenges').collection.createIndex({ expiresAt: 1 }, { expireAfterSeconds: 86400, name: 'expires_ttl' }) } catch (e) { payload.logger.warn({ err: e, msg: '[auth] index not made' }) }
}

/* ---------- sessions ---------- */

/** A sign-in token for this member with a new session. The account's other sessions end, except `keep` (its other devices). */
async function issueSession(payload: Payload, memberId: string, keep: string[] = []) {
  const cfg = payload.collections.members.config
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const user = (await payload.db.findOne({ collection: 'members', where: { id: { equals: memberId } } })) as any
  if (!user) throw new Error('member not found')
  user.sessions = (user.sessions || []).filter((s: { id: string }) => keep.includes(s.id))
  const req = await createLocalReq({}, payload)
  const { sid } = await addSessionToUser({ collectionConfig: cfg, payload, req, user })
  const fieldsToSign = getFieldsToSign({ collectionConfig: cfg, email: user.email, sid, user: { ...user, collection: 'members' } })
  const { token, exp } = await jwtSign({ fieldsToSign, secret: payload.secret, tokenExpiration: cfg.auth.tokenExpiration })
  return { token, exp, sid: sid as string, name: String(user.displayName || '') }
}

/** The session ids of an account that haven't run out. */
async function liveSessions(payload: Payload, memberId: string): Promise<Set<string>> {
  const raw = (await payload.db.findOne({ collection: 'members', where: { id: { equals: memberId } } })) as { sessions?: { id: string; expiresAt: string | Date }[] } | null
  return new Set((raw?.sessions || []).filter((s) => new Date(s.expiresAt) > now()).map((s) => s.id))
}

/** The sessions of the account's active devices, but not of `but`. */
async function sidsOf(payload: Payload, memberId: string, but?: string) {
  const res = await payload.find({ collection: 'member-devices', where: { and: [{ member: { equals: memberId } }, { active: { equals: true } }] }, pagination: false, depth: 0, overrideAccess: true, showHiddenFields: true })
  return res.docs.filter((d) => d.deviceId !== but && d.sid).map((d) => d.sid as string)
}

/** The main phone signed in now (its session still alive), or null. */
async function activeDevice(payload: Payload, memberId: string): Promise<MemberDevice | null> {
  const res = await payload.find({ collection: 'member-devices', where: { and: [{ member: { equals: memberId } }, { active: { equals: true } }] }, sort: '-signedInAt', pagination: false, depth: 0, overrideAccess: true, showHiddenFields: true })
  if (!res.docs.length) return null
  const live = await liveSessions(payload, memberId)
  return res.docs.find((d) => numberOf(d) === 1 && d.sid && live.has(d.sid)) || null
}

type DeviceInfo = { id: string; name: string; platform: 'ios' | 'android' | 'web' | null; app: string; key: string; link: boolean }
function deviceOf(ctx: Ctx, b: Body): DeviceInfo {
  const d = (b.device && typeof b.device === 'object' ? b.device : {}) as Body
  const id = str(d.id, 64).trim()
  if (!/^[A-Za-z0-9_-]{8,64}$/.test(id)) throw new ChatError(ctx.t('auth.err.device'))
  const p = str(d.platform, 10)
  const key = str(d.key, 100).trim()
  return { id, name: str(d.name, 60).trim() || 'Device', platform: p === 'ios' || p === 'android' || p === 'web' ? p : null, app: str(d.app, 20), key: keyOf(key) ? key : '', link: d.link === true }
}

/** A device key: a P-256 public point (65 bytes: 04 · x · y), base64url; null when it isn't one. */
function keyOf(b64: string): KeyObject | null {
  if (!/^[A-Za-z0-9_-]{87}$/.test(b64)) return null
  const raw = Buffer.from(b64, 'base64url')
  if (raw.length !== 65 || raw[0] !== 4) return null
  try { return createPublicKey({ key: { kty: 'EC', crv: 'P-256', x: raw.subarray(1, 33).toString('base64url'), y: raw.subarray(33).toString('base64url') }, format: 'jwk' }) } catch { return null }
}
const deviceView = (d: MemberDevice) => ({
  id: d.deviceId, name: d.name || 'Device', platform: d.platform || null, app: d.appVersion || null,
  signedInAt: d.signedInAt ? Date.parse(d.signedInAt) : null, lastSeenAt: d.lastSeenAt ? Date.parse(d.lastSeenAt) : null,
  signedOutAt: d.signedOutAt ? Date.parse(d.signedOutAt) : null, endReason: d.endReason || null, active: !!d.active, main: numberOf(d) === 1,
})

/* ---------- the challenge ---------- */

const emailHint = (e: string) => { const [u, dom] = e.split('@'); return (u.length <= 2 ? u[0] + '*' : u.slice(0, 2) + '*'.repeat(Math.min(6, u.length - 2))) + '@' + dom }
const newCode = () => String(randomInt(0, 1_000_000)).padStart(6, '0')

/** The email's sign-in link: a new secret each time a code is sent (stored hashed). None when the site address isn't set. */
const linkHash = (id: string, secret: string) => codeHash(id, 'L:' + secret)
function newLink(id: string): { url: string; hash: string } | null {
  const site = process.env.SITE_URL ? siteUrl() : ''
  if (!site) return null
  const secret = randomBytes(24).toString('base64url')
  return { url: `${site}/signin#${id}.${secret}`, hash: linkHash(id, secret) }
}

async function deliver(ctx: Ctx, ch: AuthChallenge, code: string, to: { via: 'email' | 'device'; memberId?: string }, link?: string | null) {
  if (to.via === 'device' && to.memberId) {
    // (the main phone only: with a linked device in hand nobody can take the account)
    const main = await activeDevice(ctx.payload, to.memberId)
    const ask = { name: ch.deviceName || 'Device', platform: ch.platform || null }
    broadcast({ type: 'authCode', id: String(ch.id), code, device: ask, at: Date.now(), expiresAt: Date.parse(ch.expiresAt) }, { sids: main?.sid ? [main.sid] : [] })
    void pushToMember(ctx.payload, to.memberId, { title: ctx.t('auth.push.title'), body: ctx.t('auth.push.body', { code, device: ask.name }), tag: 'auth', data: { kind: 'authCode', id: String(ch.id) } }, main?.deviceId)
    return true
  }
  const device = ch.deviceName || 'Device'
  const look = mailHtml({
    title: ctx.t('auth.mail.codeTitle'),
    preheader: ctx.t('auth.mail.subject', { code }),
    intro: [ctx.t('auth.mail.codeIntro', { device })],
    code,
    button: link ? { label: ctx.t('auth.mail.button'), url: link, hint: ctx.t('auth.mail.buttonHint') } : undefined,
    after: [ctx.t('auth.mail.expires'), ctx.t('auth.mail.notYou')],
    footer: ctx.t('auth.mail.footer', { email: ch.email }),
  })
  return sendMail(ctx.payload, { to: ch.email, subject: ctx.t('auth.mail.subject', { code }), text: link ? ctx.t('auth.mail.bodyLink', { code, device, link }) : ctx.t('auth.mail.body', { code, device }), ...look })
}

/** 1 · a code for this email, from this device. Same answer for any email (accounts aren't revealed), except that a
 *  code sent to the other device says which one. */
export async function authStart(ctx: Ctx, b: Body) {
  const p = ctx.payload
  const email = str(b.email, 200).trim().toLowerCase()
  if (!EMAIL_RE.test(email)) throw new ChatError(ctx.t('auth.err.email'))
  const dev = deviceOf(ctx, b)
  const found = await p.find({ collection: 'members', where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true })
  const member = found.docs[0] || null
  const fixed = reviewCode(email, member)   // (a store reviewer: a code that never changes, sent nowhere)
  // (several reviewers use one address: only the sign-ins that didn't end well count for them)
  const hour = await p.count({ collection: 'auth-challenges', where: { and: [{ email: { equals: email } }, { createdAt: { greater_than: new Date(Date.now() - 3600e3).toISOString() } }, ...(fixed ? [{ stage: { not_equals: 'done' } }] : [])] }, overrideAccess: true })
  if (hour.totalDocs >= PER_HOUR) throw new ChatError(ctx.t('auth.err.tooMany'), 429)
  // the code goes to the device signed in now, unless it is this very device (app reinstalled) or there is none
  const other = member && !fixed ? await activeDevice(p, String(member.id)) : null
  const via: 'email' | 'device' = other && other.deviceId !== dev.id && b.via !== 'email' ? 'device' : 'email'
  if (via === 'email' && !fixed && !(await mailReady(ctx.payload))) throw new ChatError(ctx.t('auth.err.mailOff'), 503)
  const token = randomBytes(32).toString('base64url'), code = fixed ?? newCode()
  const ch = await p.create({
    collection: 'auth-challenges', overrideAccess: true,
    data: {
      email, member: member?.id, deviceId: dev.id, deviceName: dev.name, platform: dev.platform, appVersion: dev.app || undefined,
      via, stage: 'code', tokenHash: sha(token), tries: 0, pwTries: 0, sends: 1, sentAt: now().toISOString(), expiresAt: new Date(Date.now() + CODE_TTL).toISOString(),
      ...(dev.key ? { deviceKey: dev.key } : {}), ...(dev.link ? { canLink: true } : {}),
    },
  })
  const link = via === 'email' && !fixed ? newLink(String(ch.id)) : null
  await p.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { codeHash: codeHash(String(ch.id), code), ...(via === 'device' ? { codeBox: seal(code, String(ch.id)) } : {}), ...(link ? { linkHash: link.hash } : {}) } })
  if (!fixed && !(await deliver(ctx, ch, code, { via, memberId: member ? String(member.id) : undefined }, link?.url))) throw new ChatError(ctx.t('auth.err.mailOff'), 503)
  return {
    id: String(ch.id), token, via, email: emailHint(email), expiresAt: Date.parse(ch.expiresAt), resendIn: RESEND_MS / 1000,
    ...(via === 'device' && other ? { device: { name: other.name || 'Device', platform: other.platform || null } } : {}),
  }
}

async function loadChallenge(ctx: Ctx, b: Body) {
  const id = str(b.id, 40), token = str(b.token, 100)
  if (!/^[a-f0-9]{24}$/.test(id) || !token) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  const ch = await ctx.payload.findByID({ collection: 'auth-challenges', id, depth: 0, overrideAccess: true, showHiddenFields: true, disableErrors: true })
  if (!ch || !ch.tokenHash || !same(sha(token), ch.tokenHash)) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  if (ch.stage === 'denied') throw new ChatError(ctx.t('auth.err.denied'), 403)
  if (ch.stage === 'done' || ch.stage === 'expired' || Date.parse(ch.expiresAt) < Date.now()) {
    if (ch.stage !== 'expired' && ch.stage !== 'done') await ctx.payload.update({ collection: 'auth-challenges', id, data: { stage: 'expired' }, overrideAccess: true })
    // after the code was accepted (name / password step) the wait is for the next step, not the code
    throw new ChatError(ctx.t(ch.stage === 'name' || ch.stage === 'password' ? 'auth.err.expiredStep' : 'auth.err.expired'), 410)
  }
  return ch
}

/** How a challenge is going (the asking device polls it while the code is on the other device: denied shows at once). */
export async function authStatus(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  return { stage: ch.stage, via: ch.via, expiresAt: Date.parse(ch.expiresAt) }
}

/** The account a sign-in is for (its role decides about the reviewers' code). */
async function reviewed(ctx: Ctx, ch: AuthChallenge) {
  const id = relId(ch.member)
  return id ? ctx.payload.findByID({ collection: 'members', id, depth: 0, overrideAccess: true, disableErrors: true }) : null
}

/** Send the code again (after a minute), or by email instead of the other device (`via: 'email'`). A new code each time. */
export async function authResend(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  if (ch.stage !== 'code') throw new ChatError(ctx.t('auth.err.challenge'), 409)
  const toEmail = b.via === 'email' || ch.via === 'email'
  const fixed = reviewCode(ch.email, await reviewed(ctx, ch))
  const wait = (ch.sentAt ? Date.parse(ch.sentAt) : 0) + RESEND_MS - Date.now()
  // switching to email is allowed at once; another send to the same place waits a minute
  if ((!toEmail || ch.via === 'email') && wait > 0) throw new ChatError(ctx.t('auth.err.wait', { s: Math.ceil(wait / 1000) }), 429)
  if ((ch.sends || 0) >= MAX_SENDS) throw new ChatError(ctx.t('auth.err.tooMany'), 429)
  if (toEmail && !fixed && !(await mailReady(ctx.payload))) throw new ChatError(ctx.t('auth.err.mailOff'), 503)
  const code = fixed ?? newCode(), id = String(ch.id), via = toEmail ? 'email' : 'device'
  const link = via === 'email' && !fixed ? newLink(id) : null
  const upd = await ctx.payload.update({
    collection: 'auth-challenges', id, overrideAccess: true,
    data: { via, codeHash: codeHash(id, code), codeBox: via === 'device' ? seal(code, id) : null, linkHash: link ? link.hash : null, tries: 0, sends: (ch.sends || 0) + 1, sentAt: now().toISOString(), expiresAt: new Date(Date.now() + CODE_TTL).toISOString() },
  })
  if (!fixed && !(await deliver(ctx, upd, code, { via, memberId: relId(ch.member) || undefined }, link?.url))) throw new ChatError(ctx.t('auth.err.mailOff'), 503)
  return { via, email: emailHint(ch.email), expiresAt: Date.parse(upd.expiresAt), resendIn: RESEND_MS / 1000 }
}

/** A forgotten two-step password whose 7 days are over is removed now. Returns the member as it is after. */
async function settleReset(payload: Payload, m: Member): Promise<Member> {
  if (m.twoStepResetAt && Date.parse(m.twoStepResetAt) <= Date.now()) {
    return (await payload.update({ collection: 'members', id: m.id, overrideAccess: true, data: { twoStepHash: null, twoStepHint: null, twoStepResetAt: null, twoStepFails: null } })) as Member
  }
  return m
}
async function memberWithSecrets(payload: Payload, id: string) {
  return (await payload.findByID({ collection: 'members', id, depth: 0, overrideAccess: true, showHiddenFields: true, disableErrors: true })) as Member | null
}

/** 2 · the code (or the email's sign-in link: `link` = the part after "#", "<id>.<secret>", or the secret alone). */
export async function authVerify(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  if (ch.stage !== 'code') throw new ChatError(ctx.t('auth.err.challenge'), 409)
  let ok: boolean
  if (typeof b.link === 'string' && b.link) {
    const raw = str(b.link, 200).replace(/^.*#/, ''), dot = raw.lastIndexOf('.')
    const lid = dot > 0 ? raw.slice(0, dot) : String(ch.id), secret = dot > 0 ? raw.slice(dot + 1) : raw
    ok = lid === String(ch.id) && /^[\w-]{20,64}$/.test(secret) && !!ch.linkHash && same(linkHash(String(ch.id), secret), ch.linkHash)
  } else {
    const code = str(b.code, 12).replace(/\D/g, '')
    ok = !!ch.codeHash && same(codeHash(String(ch.id), code), ch.codeHash)
  }
  if (!ok) {
    const tries = (ch.tries || 0) + 1
    await ctx.payload.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { tries, ...(tries >= CODE_TRIES ? { stage: 'expired' } : {}) } })
    throw new ChatError(ctx.t(tries >= CODE_TRIES ? 'auth.err.expired' : 'auth.err.code', { left: CODE_TRIES - tries }), tries >= CODE_TRIES ? 410 : 400)
  }
  // the member may have been created by another sign-in since (same email)
  let mid = relId(ch.member)
  if (!mid) {
    const f = await ctx.payload.find({ collection: 'members', where: { email: { equals: ch.email } }, limit: 1, depth: 0, overrideAccess: true })
    mid = f.docs[0] ? String(f.docs[0].id) : ''
  }
  // the code is used: from here only the stage moves on (the challenge stays valid 10 more minutes for the next step)
  const longer = new Date(Date.now() + CODE_TTL).toISOString()
  if (!mid) {
    await ctx.payload.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { stage: 'name', codeHash: null, codeBox: null, linkHash: null, expiresAt: longer } })
    return { next: 'name' }
  }
  let m = await memberWithSecrets(ctx.payload, mid)
  if (!m) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  m = await settleReset(ctx.payload, m)
  if (m.twoStepHash && reviewCode(ch.email, m)) {
    // (a reviewer who tried the two-step password would lock the next one out)
    m = (await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepHash: null, twoStepHint: null, twoStepResetAt: null, twoStepFails: null } })) as Member
    m.twoStepHash = null
  }
  if (m.twoStepHash) {
    await ctx.payload.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { stage: 'password', member: mid, codeHash: null, codeBox: null, linkHash: null, expiresAt: longer } })
    return { next: 'password', hint: m.twoStepHint || null, resetAt: m.twoStepResetAt ? Date.parse(m.twoStepResetAt) : null }
  }
  return bothOrOne(ctx, ch, mid)
}

/**
 * Proven to be the member. The code came from their main phone (it is in their hands) and the app can live next to it:
 * they choose, both phones or only this one (`auth-devices`). A code from the email never offers it: someone who reads
 * the member's email could then read along unseen. That way in replaces the phone, which is seen at once.
 */
async function bothOrOne(ctx: Ctx, ch: AuthChallenge, mid: string) {
  const main = ch.via === 'device' && ch.canLink ? await activeDevice(ctx.payload, mid) : null
  if (!main || main.deviceId === ch.deviceId) return finish(ctx, ch, mid)
  const linked = (await linkedDevices(ctx.payload, mid)).filter((d) => d.deviceId !== ch.deviceId)
  await ctx.payload.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { stage: 'devices', member: mid, codeHash: null, codeBox: null, linkHash: null, expiresAt: new Date(Date.now() + CODE_TTL).toISOString() } })
  return { next: 'devices', device: { name: main.name || 'Device', platform: main.platform || null }, both: linked.length < LINKED_MAX, max: LINKED_MAX }
}

/** 4 · `both`: this device is linked to the main phone (which still has to approve it); else it replaces it. */
export async function authDevices(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b), mid = relId(ch.member)
  if (ch.stage !== 'devices' || !mid) throw new ChatError(ctx.t('auth.err.challenge'), 409)
  if (b.both !== true) return finish(ctx, ch, mid)
  if (!(await activeDevice(ctx.payload, mid))) throw new ChatError(ctx.t('auth.err.startAgain'), 409)
  if ((await linkedDevices(ctx.payload, mid)).filter((d) => d.deviceId !== ch.deviceId).length >= LINKED_MAX) throw new ChatError(ctx.t('devices.err.max', { n: LINKED_MAX }), 409)
  return linkUp(ctx, ch, mid)
}

/** Signed in next to the main phone. Encrypted chats open once the main phone approved its keys (src/chat/devices.ts). */
async function linkUp(ctx: Ctx, ch: AuthChallenge, memberId: string) {
  const p = ctx.payload, at = now().toISOString()
  const before = await p.find({ collection: 'member-devices', where: { and: [{ member: { equals: memberId } }, { deviceId: { equals: ch.deviceId } }] }, limit: 1, depth: 0, overrideAccess: true, showHiddenFields: true })
  if (before.docs[0]?.active) await endDevice(p, before.docs[0], 'signout')   // (linked before, the app installed again)
  const n = await nextNumber(p, memberId)
  const s = await issueSession(p, memberId, await sidsOf(p, memberId, ch.deviceId))
  const data = { member: memberId, deviceId: ch.deviceId, name: ch.deviceName, platform: ch.platform, appVersion: ch.appVersion, sid: s.sid, active: true, n, link: 'waiting' as const, signedInAt: at, lastSeenAt: at, signedOutAt: null, endReason: null, publicKey: ch.deviceKey || null, lastProofAt: 0 }
  if (before.docs[0]) await p.update({ collection: 'member-devices', id: before.docs[0].id, overrideAccess: true, data })
  else await p.create({ collection: 'member-devices', overrideAccess: true, data })
  await p.update({ collection: 'members', id: memberId, overrideAccess: true, data: { twoStepFails: null, lastSeenAt: at } })
  await p.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { stage: 'done', codeHash: null, codeBox: null } })
  await mailDevice(ctx, memberId, 'auth.mail.linkedBody', ch.deviceName || 'Device')
  return { next: 'done', token: s.token, exp: s.exp, name: s.name, isNew: false, linked: true }
}

/** "Your account was signed in on …": an email to its owner, in case it wasn't them. */
async function mailDevice(ctx: Ctx, memberId: string, text: string, device: string) {
  const m = await ctx.payload.findByID({ collection: 'members', id: memberId, depth: 0, overrideAccess: true, disableErrors: true })
  if (!m?.email) return
  const body = ctx.t(text, { device })
  const [first, ...rest] = paragraphs(body)
  const look = mailHtml({ title: ctx.t('auth.mail.newDeviceTitle'), intro: [first], after: rest, footer: ctx.t('auth.mail.footer', { email: m.email }) })
  void sendMail(ctx.payload, { to: m.email, subject: ctx.t('auth.mail.newDeviceSubject'), text: body, ...look })
}

type Fails = { n?: number; until?: number }
/** 3a · the two-step password. */
export async function authPassword(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  if (ch.stage !== 'password' || !relId(ch.member)) throw new ChatError(ctx.t('auth.err.challenge'), 409)
  const mid = relId(ch.member)
  let m = await memberWithSecrets(ctx.payload, mid)
  if (!m) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  m = await settleReset(ctx.payload, m)
  if (!m.twoStepHash) return bothOrOne(ctx, ch, mid)   // removed meanwhile (reset done)
  const fails = (m.twoStepFails || {}) as Fails
  if (fails.until && fails.until > Date.now()) throw new ChatError(ctx.t('auth.err.pwLocked', { m: Math.ceil((fails.until - Date.now()) / 60e3) }), 429)
  if (!(await checkPassword(str(b.password, 200), m.twoStepHash))) {
    const n = (fails.n || 0) + 1, pwTries = (ch.pwTries || 0) + 1
    await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepFails: n >= PW_LOCK_AFTER ? { n: 0, until: Date.now() + PW_LOCK_MS } : { n } } })
    await ctx.payload.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { pwTries, ...(pwTries >= PW_TRIES ? { stage: 'expired' } : {}) } })
    throw new ChatError(ctx.t('auth.err.twoStep'), 400)
  }
  return bothOrOne(ctx, ch, mid)
}

/** 3a′ · "I forgot it": the password is removed in 7 days, unless the member stops it from the device signed in. */
export async function authPasswordForgot(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  if (ch.stage !== 'password' || !relId(ch.member)) throw new ChatError(ctx.t('auth.err.challenge'), 409)
  const mid = relId(ch.member)
  const m = await memberWithSecrets(ctx.payload, mid)
  if (!m?.twoStepHash) return { resetAt: null }
  let at = m.twoStepResetAt ? Date.parse(m.twoStepResetAt) : 0
  if (!at) {
    at = Date.now() + RESET_WAIT
    await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepResetAt: new Date(at).toISOString() } })
    broadcast({ type: 'security', what: 'twoStepReset', at }, toUid(mid))
    void pushToMember(ctx.payload, mid, { title: ctx.t('auth.push.resetTitle'), body: ctx.t('auth.push.resetBody'), tag: 'security', data: { kind: 'security' } })
    const [first, ...rest] = paragraphs(ctx.t('auth.mail.resetBody'))
    const look = mailHtml({ title: ctx.t('auth.push.resetTitle'), intro: [first], after: rest, footer: ctx.t('auth.mail.footer', { email: m.email }) })
    void sendMail(ctx.payload, { to: m.email, subject: ctx.t('auth.push.resetTitle'), text: ctx.t('auth.mail.resetBody'), ...look })
  }
  return { resetAt: at }
}

/** 3b · a new account: its username (and colours). */
export async function authName(ctx: Ctx, b: Body) {
  const ch = await loadChallenge(ctx, b)
  if (ch.stage !== 'name') throw new ChatError(ctx.t('auth.err.challenge'), 409)
  const displayName = await checkName(ctx, b.name)
  // the @username: the one chosen, or one made from the name (it can be changed later in the profile)
  const username = b.username !== undefined && String(b.username).trim() ? await checkUsername(ctx, b.username) : await suggestUsername(ctx.payload, displayName)
  const about = b.about !== undefined ? await checkAbout(ctx, b.about) : ''
  const taken = await ctx.payload.count({ collection: 'members', where: { email: { equals: ch.email } }, overrideAccess: true })
  if (taken.totalDocs) throw new ChatError(ctx.t('auth.err.startAgain'), 409)
  const created = await ctx.payload.create({
    collection: 'members',
    overrideAccess: false,   // as the public sign-up: role / status keep their defaults
    // no password to know: this account signs in with codes (a random one fills Payload's required field)
    data: { displayName, username, ...(about ? { about } : {}), email: ch.email, password: randomBytes(32).toString('base64url'), avatarGradient: isGradient(b.gradient) ? b.gradient : randomGradient() },
  })
  await autoJoin(ctx.payload, String(created.id))
  return finish(ctx, ch, String(created.id), true)
}

/** Signed in: this device becomes the account's main phone; the old one, and what was linked to it, is signed out at once. */
async function finish(ctx: Ctx, ch: AuthChallenge, memberId: string, isNew = false) {
  const p = ctx.payload, at = now().toISOString()
  const olds = await p.find({ collection: 'member-devices', where: { and: [{ member: { equals: memberId } }, { active: { equals: true } }] }, pagination: false, depth: 0, overrideAccess: true })
  for (const d of olds.docs) await p.update({ collection: 'member-devices', id: d.id, overrideAccess: true, data: { active: false, signedOutAt: at, endReason: 'replaced' } })
  const changed = olds.docs.some((d) => d.deviceId !== ch.deviceId)
  // the old device: told, then disconnected (its session ends below); its push sign-ups stop
  broadcast({ type: 'signedOut', reason: 'replaced', device: { name: ch.deviceName || 'Device', platform: ch.platform || null } }, toUid(memberId))
  dropUid(memberId)
  await p.delete({ collection: 'push-subscriptions', where: { and: [{ kind: { equals: 'member' } }, { uid: { equals: memberId } }] }, overrideAccess: true })
  // another device: the old encryption identity goes (the new device makes its own; contacts see "security code changed")
  if (changed) await dropIdentity(p, memberId)
  const s = await issueSession(p, memberId)
  const mine = await p.find({ collection: 'member-devices', where: { and: [{ member: { equals: memberId } }, { deviceId: { equals: ch.deviceId } }] }, limit: 1, depth: 0, overrideAccess: true })
  const data = { member: memberId, deviceId: ch.deviceId, name: ch.deviceName, platform: ch.platform, appVersion: ch.appVersion, sid: s.sid, active: true, n: 1, link: null, signedInAt: at, lastSeenAt: at, signedOutAt: null, endReason: null, publicKey: ch.deviceKey || null, lastProofAt: 0 }
  if (mine.docs[0]) await p.update({ collection: 'member-devices', id: mine.docs[0].id, overrideAccess: true, data })
  else await p.create({ collection: 'member-devices', overrideAccess: true, data })
  await p.update({ collection: 'members', id: memberId, overrideAccess: true, data: { activeDevice: ch.deviceId, twoStepFails: null, lastSeenAt: at } })
  await p.update({ collection: 'auth-challenges', id: ch.id, overrideAccess: true, data: { stage: 'done', member: memberId, codeHash: null, codeBox: null } })
  // a sign-in on a new device: an email to the owner (in case it wasn't them)
  if (changed && !isNew) await mailDevice(ctx, memberId, 'auth.mail.newDeviceBody', ch.deviceName || 'Device')
  return { next: 'done', token: s.token, exp: s.exp, name: s.name, isNew }
}

/* ---------- on the device signed in ---------- */

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return String(ctx.member.id)
}

/** Codes waiting for my confirmation (someone signing in on another device), to show them. */
export async function authRequests(ctx: Ctx) {
  const mid = needMember(ctx), here = await deviceOfSid(ctx.payload, mid, ctx.sid)
  if (here && numberOf(here) > 1) return { requests: [] }   // (the main phone's)
  const res = await ctx.payload.find({
    collection: 'auth-challenges', overrideAccess: true, showHiddenFields: true, depth: 0, pagination: false, sort: '-createdAt',
    where: { and: [{ member: { equals: mid } }, { via: { equals: 'device' } }, { stage: { equals: 'code' } }, { expiresAt: { greater_than: now().toISOString() } }] },
  })
  return {
    requests: res.docs.map((c) => ({ id: String(c.id), code: c.codeBox ? unseal(c.codeBox, String(c.id)) : null, device: { name: c.deviceName || 'Device', platform: c.platform || null }, at: Date.parse(c.createdAt), expiresAt: Date.parse(c.expiresAt) })).filter((r) => r.code),
  }
}

/** "It wasn't me": the sign-in is refused. */
export async function authDeny(ctx: Ctx, b: Body) {
  const mid = needMember(ctx)
  const id = str(b.id, 40)
  const ch = /^[a-f0-9]{24}$/.test(id) ? await ctx.payload.findByID({ collection: 'auth-challenges', id, depth: 0, overrideAccess: true, disableErrors: true }) : null
  if (!ch || relId(ch.member) !== mid) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  if (ch.stage === 'code' || ch.stage === 'password') await ctx.payload.update({ collection: 'auth-challenges', id, overrideAccess: true, data: { stage: 'denied', codeHash: null, codeBox: null } })
  return {}
}

/** This device, the others signed in, and the earlier ones (Settings → Devices). */
export async function devices(ctx: Ctx) {
  const mid = needMember(ctx)
  const res = await ctx.payload.find({ collection: 'member-devices', where: { member: { equals: mid } }, sort: '-signedInAt', limit: HISTORY, depth: 0, overrideAccess: true, showHiddenFields: true })
  const cur = res.docs.find((d) => d.active && d.sid && d.sid === ctx.sid) || res.docs.find((d) => d.active) || null
  const others = res.docs.filter((d) => d.active && d !== cur)
  const keys = await ctx.payload.find({ collection: 'e2ee-identities', where: { member: { equals: mid } }, pagination: false, depth: 0, overrideAccess: true })
  return {
    current: cur ? deviceView(cur) : null,
    // signed in too. `identityKey` of one that waits: the main phone shows its code and signs it (device-approve)
    others: others.map((d) => ({ ...deviceView(d), n: numberOf(d), waiting: numberOf(d) > 1 && d.link !== 'ok', identityKey: keys.docs.find((k) => (k.n || 1) === numberOf(d))?.identityKey || null })),
    max: LINKED_MAX,
    history: res.docs.filter((d) => !d.active && d !== cur).map(deviceView),
  }
}

/** Security settings as they are. */
export async function security(ctx: Ctx) {
  const mid = needMember(ctx)
  const m = await memberWithSecrets(ctx.payload, mid)
  return { email: m?.email || null, twoStep: !!m?.twoStepHash, hint: m?.twoStepHint || null, resetAt: m?.twoStepResetAt ? Date.parse(m.twoStepResetAt) : null }
}

async function needCurrent(ctx: Ctx, m: Member, given: unknown) {
  const fails = (m.twoStepFails || {}) as Fails
  if (fails.until && fails.until > Date.now()) throw new ChatError(ctx.t('auth.err.pwLocked', { m: Math.ceil((fails.until - Date.now()) / 60e3) }), 429)
  if (!(await checkPassword(str(given, 200), m.twoStepHash))) {
    const n = (fails.n || 0) + 1
    await ctx.payload.update({ collection: 'members', id: m.id, overrideAccess: true, data: { twoStepFails: n >= PW_LOCK_AFTER ? { n: 0, until: Date.now() + PW_LOCK_MS } : { n } } })
    throw new ChatError(ctx.t('auth.err.twoStep'), 400)
  }
}

/** Turn on or change the two-step password (`current` needed to change it). */
export async function twoStepSet(ctx: Ctx, b: Body) {
  const mid = needMember(ctx)
  const m = await memberWithSecrets(ctx.payload, mid)
  if (!m) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  if (m.twoStepHash) await needCurrent(ctx, m, b.current)
  const pw = str(b.password, 200)
  if (pw.length < 8) throw new ChatError(ctx.t('auth.err.password'))
  const hint = str(b.hint, 60).trim()
  if (hint && hint.toLowerCase().includes(pw.toLowerCase())) throw new ChatError(ctx.t('auth.err.hint'))
  await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepHash: await hashPassword(pw), twoStepHint: hint || null, twoStepResetAt: null, twoStepFails: null } })
  return { twoStep: true, hint: hint || null }
}

/** Turn it off (with the password). */
export async function twoStepOff(ctx: Ctx, b: Body) {
  const mid = needMember(ctx)
  const m = await memberWithSecrets(ctx.payload, mid)
  if (!m?.twoStepHash) return { twoStep: false }
  await needCurrent(ctx, m, b.current)
  await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepHash: null, twoStepHint: null, twoStepResetAt: null, twoStepFails: null } })
  return { twoStep: false }
}

/** Stop a pending "forgot my two-step password" (it wasn't me). */
export async function twoStepResetCancel(ctx: Ctx) {
  const mid = needMember(ctx)
  await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { twoStepResetAt: null } })
  return { resetAt: null }
}

/* ---------- the older email + password sign-in (website) ---------- */

/** Before a password sign-in: refused when a device is signed in (the code must go there) or a two-step password is set. */
export async function passwordSignInAllowed(ctx: Ctx, email: string) {
  const f = await ctx.payload.find({ collection: 'members', where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true, showHiddenFields: true })
  const m = f.docs[0] as Member | undefined
  if (!m) return
  if (m.twoStepHash || (await activeDevice(ctx.payload, String(m.id)))) throw new ChatError(ctx.t('auth.err.useCode'), 409)
}

/** After a password sign-in: that session is the only one, and the browser / app is the account's device. */
export async function afterPasswordSignIn(ctx: Ctx, token: string, web: boolean) {
  let claims: { id?: string; sid?: string } = {}
  try { claims = JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString('utf8')) } catch { return }
  const mid = String(claims.id || ''), sid = String(claims.sid || '')
  if (!mid || !sid) return
  // only this session stays
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const user = (await ctx.payload.db.findOne({ collection: 'members', where: { id: { equals: mid } } })) as any
  if (user) await ctx.payload.db.updateOne({ collection: 'members', id: mid, data: { sessions: (user.sessions || []).filter((s: { id: string }) => s.id === sid) }, returning: false })
  await endLinked(ctx.payload, mid, 'replaced')
  const at = now().toISOString(), deviceId = (web ? 'web-' : 'pw-') + sid.replace(/-/g, '').slice(0, 20)
  await ctx.payload.update({ collection: 'member-devices', where: { and: [{ member: { equals: mid } }, { active: { equals: true } }] }, overrideAccess: true, data: { active: false, signedOutAt: at, endReason: 'replaced' } })
  await ctx.payload.create({ collection: 'member-devices', overrideAccess: true, data: { member: mid, deviceId, name: web ? 'Website' : 'App', platform: web ? 'web' : null, sid, active: true, signedInAt: at, lastSeenAt: at } })
  await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { activeDevice: deviceId } })
}

/** Signing out: this device is no longer one of the account's. The main phone: the ones linked to it go too. */
export async function deviceSignedOut(ctx: Ctx) {
  if (!ctx.member) return
  const mid = String(ctx.member.id), d = await deviceOfSid(ctx.payload, mid, ctx.sid)
  if (!d) return
  if (numberOf(d) > 1) return endDevice(ctx.payload, d, 'signout')
  await endLinked(ctx.payload, mid, 'main')
  await ctx.payload.update({ collection: 'member-devices', id: d.id, overrideAccess: true, data: { active: false, signedOutAt: now().toISOString(), endReason: 'signout' } })
  await ctx.payload.update({ collection: 'members', id: mid, overrideAccess: true, data: { activeDevice: null } })
}

/** The token of the current session again (renewal keeps the device). Used by `refresh`. */
export async function touchDevice(ctx: Ctx) {
  if (!ctx.member || !ctx.sid) return
  await ctx.payload.update({ collection: 'member-devices', where: { and: [{ member: { equals: String(ctx.member.id) } }, { sid: { equals: ctx.sid } }] }, overrideAccess: true, data: { lastSeenAt: now().toISOString() } }).catch(() => {})
}

/* ---------- new tokens with the device key ---------- */

const PROOF_WINDOW = 5 * 60e3       // a proof's time may differ from the server's by 5 minutes
const RENEW_MAX = 30                // proofs per device in 10 minutes
const renewTries = new Map<string, { n: number; t: number }>()

/**
 * A new token for the device that proves it holds its key (see the top of this file). No sign-in needed: the proof is
 * the sign-in. 401 = this device is no longer the account's device (the phone signs out); 409 = the phone's clock is
 * off (nothing is ended; the phone tries again later).
 */
export async function sessionRenew(ctx: Ctx, b: Body) {
  const id = str(b.device, 64).trim(), at = Number(b.at), sig = str(b.sig, 200)
  if (!/^[A-Za-z0-9_-]{8,64}$/.test(id) || !Number.isFinite(at) || !/^[A-Za-z0-9_-]{80,100}$/.test(sig)) throw new ChatError(ctx.t('auth.err.challenge'), 400)
  const tries = renewTries.get(id), t0 = Date.now()
  if (tries && t0 - tries.t < 600e3) {
    if (tries.n >= RENEW_MAX) throw new ChatError(ctx.t('auth.err.tooMany'), 429)
    tries.n++
  } else renewTries.set(id, { n: 1, t: t0 })
  if (renewTries.size > 5000) for (const [k, v] of renewTries) if (t0 - v.t > 600e3) renewTries.delete(k)
  const p = ctx.payload
  const found = await p.find({ collection: 'member-devices', where: { and: [{ deviceId: { equals: id } }, { active: { equals: true } }] }, sort: '-signedInAt', limit: 1, depth: 0, overrideAccess: true, showHiddenFields: true })
  const d = found.docs[0]
  const key = d?.publicKey ? keyOf(d.publicKey) : null
  const gone = new ChatError(ctx.t('auth.err.deviceGone'), 401)
  if (!d || !key) throw gone
  if (Math.abs(t0 - at) > PROOF_WINDOW) throw new ChatError(ctx.t('auth.err.clock'), 409)
  if (at <= (d.lastProofAt || 0)) throw gone          // the same proof twice
  let ok = false
  try { ok = verifySignature('sha256', Buffer.from(`oc-renew:v1:${id}:${at}`), { key, dsaEncoding: 'ieee-p1363' }, Buffer.from(sig, 'base64url')) } catch { ok = false }
  if (!ok) throw gone
  const memberId = relId(d.member)
  if (!(await p.findByID({ collection: 'members', id: memberId, depth: 0, overrideAccess: true, disableErrors: true }))) throw gone
  const s = await issueSession(p, memberId, await sidsOf(p, memberId, d.deviceId))
  const stamp = now().toISOString()
  await p.update({ collection: 'member-devices', id: d.id, overrideAccess: true, data: { sid: s.sid, lastProofAt: at, lastSeenAt: stamp } })
  if (d.sid) moveSid(d.sid, s.sid)
  await p.update({ collection: 'members', id: memberId, overrideAccess: true, data: { lastSeenAt: stamp } })
  return { token: s.token, exp: s.exp, name: s.name }
}

/** The key of a device whose sign-in began before keys existed. Only once: a device that has a key keeps it. */
export async function deviceKeySet(ctx: Ctx, b: Body) {
  needMember(ctx)
  const key = str(b.key, 100).trim()
  if (!keyOf(key)) throw new ChatError(ctx.t('auth.err.device'))
  const mid = String(ctx.member!.id)
  const res = await ctx.payload.find({ collection: 'member-devices', where: { and: [{ member: { equals: mid } }, { active: { equals: true } }] }, pagination: false, depth: 0, overrideAccess: true, showHiddenFields: true })
  const mine = res.docs.find((d) => ctx.sid && d.sid === ctx.sid)
  if (!mine) throw new ChatError(ctx.t('auth.err.challenge'), 404)
  if (mine.publicKey) throw new ChatError(ctx.t('auth.err.generic'), 409)
  await ctx.payload.update({ collection: 'member-devices', id: mine.id, overrideAccess: true, data: { publicKey: key, lastProofAt: 0 } })
  return {}
}
