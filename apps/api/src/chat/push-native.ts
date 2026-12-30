/*
 * Notifications to the mobile app (native push), next to the browsers' Web Push in push.ts.
 *
 * push.ts decides who hears about a message and what it says; this file only delivers it to a phone, through one of:
 *  - Expo     (app built with Expo):  EXPO_ACCESS_TOKEN, or EXPO_PUSH=on when the Expo project doesn't require a token
 *  - FCM      (Android, Firebase):    FCM_SERVICE_ACCOUNT = the service account JSON (or the same JSON in base64)
 *  - APNs     (iOS, Apple):           APNS_KEY (.p8 contents, or base64), APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID,
 *                                     APNS_PRODUCTION=true for App Store / TestFlight builds (else the sandbox)
 *  - test     (development only):     PUSH_TEST=on and NODE_ENV ≠ production. Nothing leaves the server: each notification
 *                                     is kept in memory (last 200) and shown by GET /docs/test-push?token=test-…, so
 *                                     the app's notification flow can be tried without Firebase or Apple.
 * A service whose settings are missing is simply not offered (GET /chat-api/config → push.native lists those that work).
 * Only Node's own modules are used (fetch, crypto, http2): nothing to install.
 *
 * `send` answers 'ok', 'gone' (the phone no longer has this token: the caller forgets it) or 'failed'.
 */
import { createPrivateKey, createSign, sign as cryptoSign, type KeyObject } from 'crypto'
import http2 from 'http2'

export type NativeKind = 'expo' | 'fcm' | 'apns' | 'test'
export const NATIVE_KINDS: NativeKind[] = ['expo', 'fcm', 'apns', 'test']
/** call: an incoming call — high priority, short-lived, data only on Android (the app rings), a VoIP push on iPhones when
 *  APNS_VOIP=on (the app's VoIP certificate topic "<bundle>.voip", for CallKit) */
/** silent: nothing shown, the app wakes in the background to sync (data only, normal priority; iPhones: a background push) */
/** msg: a chat message. `reply`: this person may write there, so the notification offers Reply. `draws`: the phone's app
 *  draws it itself (Android; an older app does not, and gets a ready-made notification without the button).
 *  who / said: the sender and the text apart (who is empty when the text is hidden on the lock screen) */
/** sealed: end-to-end encrypted. The server can't read it (`said` is only "New message"): the phone opens it and shows its words.
 *  face / roomFace: the sender's picture and the group's (a photo's address and the colours behind the initials) */
export type Face = { pic?: string; tint?: string }
export type NativeMsg = { who: string; said: string; reply: boolean; draws: boolean; expiresAt?: number; sealed?: boolean; face?: Face; roomFace?: Face; words: { reply: string; hint: string; me: string; channel: string; failed: string } }
export type NativeNote = { title: string; body: string; tag: string; data: Record<string, string>; call?: boolean; silent?: boolean; voip?: boolean; msg?: NativeMsg }
/** iPhone calls go out as VoIP pushes (they wake the app and ring through CallKit) when the server is set up for it */
export const voipOn = () => /^(1|true|on|yes)$/i.test(env('APNS_VOIP'))
export type SendResult = 'ok' | 'gone' | 'failed'

const env = (k: string) => (process.env[k] || '').trim()
/** a value given either as is or base64-encoded (handier for multi-line keys in hosting dashboards) */
function textOrBase64(v: string) {
  if (!v || v.startsWith('{') || v.includes('-----BEGIN')) return v
  try { return Buffer.from(v, 'base64').toString('utf8') } catch { return v }
}
const b64url = (b: Buffer | string) => Buffer.from(b).toString('base64url')

/** Which phone services are set up on this server. */
export function nativeKinds(): NativeKind[] {
  return NATIVE_KINDS.filter((k) => (k === 'expo' ? expoReady() : k === 'fcm' ? !!fcmAccount() : k === 'apns' ? !!apnsSetup() : testPushOn()))
}

/** Is this a plausible device token for that service? (checked before it is stored) */
export function validToken(kind: NativeKind, token: string) {
  if (kind === 'expo') return /^Expo(nent)?PushToken\[[^\]\s]{10,200}\]$/.test(token)
  if (kind === 'apns') return /^[a-f0-9]{64,200}$/i.test(token)
  if (kind === 'test') return /^test-[\w-]{3,80}$/.test(token)
  return /^[\w:.\-]{20,4096}$/.test(token)
}

export async function send(kind: NativeKind, token: string, n: NativeNote): Promise<SendResult> {
  try {
    if (kind === 'expo') return await sendExpo(token, n)
    if (kind === 'fcm') return await sendFcm(token, n)
    if (kind === 'test') return sendTest(token, n)
    return await sendApns(token, n)
  } catch (e) {
    console.error('[push] ' + kind + ' send failed: ' + (e as Error).message)
    return 'failed'
  }
}

/* ---------- test (development only) ---------- */
export type TestNote = NativeNote & { at: number; token: string }
const testBox = globalThis as unknown as { __ocTestPush?: TestNote[] }
/** test notifications are offered only outside production, when PUSH_TEST=on */
export const testPushOn = () => process.env.NODE_ENV !== 'production' && /^(on|true|1)$/i.test(env('PUSH_TEST'))
function sendTest(token: string, n: NativeNote): SendResult {
  if (!testPushOn()) return 'failed'
  const box = (testBox.__ocTestPush ||= [])
  box.unshift({ ...n, at: Date.now(), token })
  box.length = Math.min(box.length, 200)
  console.log(`[push] test → ${token}: ${n.title} — ${n.body}`)
  return 'ok'
}
/** what was "sent" to a test device, newest first */
export const testNotes = (token: string) => (testBox.__ocTestPush || []).filter((x) => x.token === token)

/* ---------- Expo ---------- */
function expoReady() {
  return !!env('EXPO_ACCESS_TOKEN') || /^(on|true|1)$/i.test(env('EXPO_PUSH'))
}
async function sendExpo(token: string, n: NativeNote): Promise<SendResult> {
  const headers: Record<string, string> = { 'content-type': 'application/json', accept: 'application/json' }
  if (env('EXPO_ACCESS_TOKEN')) headers.authorization = 'Bearer ' + env('EXPO_ACCESS_TOKEN')
  const r = await fetch('https://exp.host/--/api/v2/push/send', {
    method: 'POST',
    headers,
    body: JSON.stringify(n.silent
      ? { to: token, data: n.data, _contentAvailable: true, priority: 'normal', ttl: 3600 }
      : { to: token, title: n.title, body: n.body, data: n.data, sound: 'default', priority: 'high', channelId: 'messages', threadId: n.tag, ttl: 24 * 3600 }),
    signal: AbortSignal.timeout(15000),
  })
  const res = (await r.json().catch(() => null)) as { data?: { status?: string; details?: { error?: string }; message?: string } } | null
  const ticket = res?.data
  if (r.ok && ticket?.status === 'ok') return 'ok'
  if (ticket?.details?.error === 'DeviceNotRegistered') return 'gone'
  console.error('[push] expo: ' + r.status + ' ' + (ticket?.details?.error || ticket?.message || ''))
  return 'failed'
}

/* Google refuses the whole message (400) when a data field has one of its own names: "from", "message_type", "notification",
   and anything that starts with "google" or "gcm". An incoming call says who calls in `from`: phones get it as `caller`. */
const RESERVED = /^(from|message_type|notification|google.*|gcm.*)$/i
export function fcmData(data: Record<string, string>): Record<string, string> {
  return Object.fromEntries(Object.entries(data).map(([k, v]) => [k === 'from' ? 'caller' : RESERVED.test(k) ? 'x_' + k : k, String(v)]))
}

/** What an Android app that draws its own notifications gets (texts only: FCM takes nothing else). */
export function drawnData(n: NativeNote): Record<string, string> {
  const m = n.msg as NativeMsg
  return {
    ...n.data, title: n.title, who: m.who, said: m.said,
    ...(m.reply ? { reply: m.words.reply, hint: m.words.hint } : {}),
    ...(m.expiresAt ? { until: String(m.expiresAt) } : {}),
    ...(m.sealed ? { sealed: '1' } : {}),
    ...(m.face?.pic ? { pic: m.face.pic } : {}), ...(m.face?.tint ? { tint: m.face.tint } : {}),
    ...(m.roomFace?.pic ? { roomPic: m.roomFace.pic } : {}), ...(m.roomFace?.tint ? { roomTint: m.roomFace.tint } : {}),
    me: m.words.me, channel: m.words.channel, failed: m.words.failed,
  }
}
/** iPhones: the kind of notification whose Reply button the app registered (Notices.swift) */
export const REPLY_CATEGORY = 'message'
const category = (n: NativeNote) => (n.msg?.reply ? { category: REPLY_CATEGORY } : {})

/* ---------- FCM (Firebase Cloud Messaging, HTTP v1) ---------- */
type Account = { project_id: string; client_email: string; private_key: string; token_uri?: string }
let account: Account | null | undefined
function fcmAccount(): Account | null {
  if (account !== undefined) return account
  const raw = textOrBase64(env('FCM_SERVICE_ACCOUNT'))
  account = null
  if (!raw) return null
  try {
    const a = JSON.parse(raw) as Account
    if (a.project_id && a.client_email && a.private_key) account = a
    else console.error('[push] FCM_SERVICE_ACCOUNT lacks project_id / client_email / private_key')
  } catch { console.error('[push] FCM_SERVICE_ACCOUNT is not valid JSON') }
  return account
}
let google: { token: string; until: number } | null = null
/** a short-lived Google access token, from the service account (signed JWT → OAuth), kept until 5 min before it ends */
async function googleToken(a: Account) {
  if (google && google.until > Date.now()) return google.token
  const aud = a.token_uri || 'https://oauth2.googleapis.com/token'
  const now = Math.floor(Date.now() / 1000)
  const head = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))
  const claims = b64url(JSON.stringify({ iss: a.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud, iat: now, exp: now + 3600 }))
  const sig = createSign('RSA-SHA256').update(head + '.' + claims).sign(a.private_key)
  const r = await fetch(aud, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: head + '.' + claims + '.' + b64url(sig) }),
    signal: AbortSignal.timeout(15000),
  })
  const j = (await r.json().catch(() => ({}))) as { access_token?: string; expires_in?: number; error?: string }
  if (!r.ok || !j.access_token) throw new Error('Google sign-in refused (' + (j.error || r.status) + ')')
  google = { token: j.access_token, until: Date.now() + ((j.expires_in || 3600) - 300) * 1000 }
  return google.token
}
/** The message as Google takes it (FCM HTTP v1). */
export function fcmMessage(token: string, n: NativeNote) {
  return n.silent ? {
    token,
    data: fcmData(n.data),
    android: { priority: 'normal', ttl: '3600s', collapse_key: n.tag.slice(0, 64) },
    apns: { headers: { 'apns-push-type': 'background', 'apns-priority': '5', 'apns-collapse-id': n.tag.slice(0, 64) }, payload: { aps: { 'content-available': 1 } } },
  } : n.call ? {
    token,
    data: { ...fcmData(n.data), title: n.title, body: n.body },
    android: { priority: 'high', ttl: '45s' },
    apns: { headers: { 'apns-priority': '10', 'apns-expiration': String(Math.floor(Date.now() / 1000) + 45) }, payload: { aps: { alert: { title: n.title, body: n.body }, sound: 'default' } } },
  } : n.msg?.draws ? {
    token,
    data: fcmData(drawnData(n)),
    android: { priority: 'high', ttl: '86400s', collapse_key: n.tag.slice(0, 64) },
  } : {
    token,
    notification: { title: n.title, body: n.body },
    data: fcmData(n.data),
    android: { priority: 'high', ttl: '86400s', collapse_key: n.tag.slice(0, 64), notification: { tag: n.tag, channel_id: 'messages', sound: 'default' } },
    apns: { headers: { 'apns-collapse-id': n.tag.slice(0, 64) }, payload: { aps: { sound: 'default', 'thread-id': n.tag, ...category(n) } } },
  }
}
async function sendFcm(token: string, n: NativeNote): Promise<SendResult> {
  const a = fcmAccount(); if (!a) return 'failed'
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(a.project_id)}/messages:send`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: 'Bearer ' + (await googleToken(a)) },
    body: JSON.stringify({ message: fcmMessage(token, n) }),
    signal: AbortSignal.timeout(15000),
  })
  if (r.ok) return 'ok'
  const j = (await r.json().catch(() => ({}))) as { error?: { status?: string; message?: string; details?: { errorCode?: string }[] } }
  const code = j.error?.details?.find((d) => d.errorCode)?.errorCode || j.error?.status || ''
  if (r.status === 404 || code === 'UNREGISTERED') return 'gone'
  if (r.status === 401) google = null   // the access token was refused: get a new one next time
  // (which push, and Google's own words: a refused call push went unnoticed for lack of them)
  console.error(`[push] fcm refused a "${n.data.kind || 'note'}" push: ${r.status} ${code} ${(j.error?.message || '').slice(0, 200)}`)
  return 'failed'
}

/* ---------- APNs (Apple Push Notification service, token-based auth over HTTP/2) ---------- */
type Apns = { key: KeyObject; keyId: string; teamId: string; topic: string; host: string }
let apns: Apns | null | undefined
function apnsSetup(): Apns | null {
  if (apns !== undefined) return apns
  apns = null
  const pem = textOrBase64(env('APNS_KEY')).replace(/\\n/g, '\n'), keyId = env('APNS_KEY_ID'), teamId = env('APNS_TEAM_ID'), topic = env('APNS_BUNDLE_ID')
  if (!pem || !keyId || !teamId || !topic) return null
  try {
    const host = /^(1|true|on|yes)$/i.test(env('APNS_PRODUCTION')) ? 'https://api.push.apple.com' : 'https://api.sandbox.push.apple.com'
    apns = { key: createPrivateKey(pem), keyId, teamId, topic, host }
  } catch { console.error('[push] APNS_KEY is not a valid .p8 key') }
  return apns
}
let apnsJwt: { token: string; at: number } | null = null
/** Apple wants the signed token renewed between 20 and 60 minutes: 40 here */
function apnsToken(a: Apns) {
  if (apnsJwt && Date.now() - apnsJwt.at < 40 * 60e3) return apnsJwt.token
  const head = b64url(JSON.stringify({ alg: 'ES256', kid: a.keyId })), claims = b64url(JSON.stringify({ iss: a.teamId, iat: Math.floor(Date.now() / 1000) }))
  const sig = cryptoSign('sha256', Buffer.from(head + '.' + claims), { key: a.key, dsaEncoding: 'ieee-p1363' })
  apnsJwt = { token: head + '.' + claims + '.' + b64url(sig), at: Date.now() }
  return apnsJwt.token
}
let session: http2.ClientHttp2Session | null = null
function apnsSession(a: Apns) {
  if (session && !session.closed && !session.destroyed) return session
  session = http2.connect(a.host)
  session.on('error', (e) => { console.error('[push] apns connection: ' + e.message); session?.destroy(); session = null })
  session.on('goaway', () => { session?.close(); session = null })
  session.setTimeout(10 * 60e3, () => { session?.close(); session = null })   // idle: let it go
  return session
}
function sendApns(token: string, n: NativeNote): Promise<SendResult> {
  const a = apnsSetup(); if (!a) return Promise.resolve('failed')
  // a VoIP push only to the phone's VoIP token (push.ts picks it); a call to a phone without one is a normal alert
  const voip = !!n.voip
  const body = JSON.stringify(n.silent ? { aps: { 'content-available': 1 }, ...n.data } : voip ? { aps: {}, ...n.data, title: n.title, body: n.body } : { aps: { alert: { title: n.title, body: n.body }, sound: 'default', 'thread-id': n.tag, 'mutable-content': 1, ...category(n) }, ...n.data })
  return new Promise((resolve) => {
    let status = 0, text = ''
    const req = apnsSession(a).request({
      ':method': 'POST',
      ':path': '/3/device/' + token,
      authorization: 'bearer ' + apnsToken(a),
      'apns-topic': voip ? a.topic + '.voip' : a.topic,
      'apns-push-type': n.silent ? 'background' : voip ? 'voip' : 'alert',
      'apns-priority': n.silent ? '5' : '10',
      'apns-expiration': String(Math.floor(Date.now() / 1000) + (n.call ? 45 : n.silent ? 3600 : 24 * 3600)),
      'apns-collapse-id': n.tag.slice(0, 64),
      'content-type': 'application/json',
    })
    req.setTimeout(15000, () => { req.close(); resolve('failed') })
    req.on('response', (h) => { status = Number(h[':status']) })
    req.setEncoding('utf8')
    req.on('data', (c) => { text += c })
    req.on('end', () => {
      if (status === 200) return resolve('ok')
      const reason = (() => { try { return (JSON.parse(text) as { reason?: string }).reason || '' } catch { return '' } })()
      // only "this phone dropped the token" forgets it; BadDeviceToken / DeviceTokenNotForTopic usually mean our settings
      // are wrong (sandbox vs production, bundle id), and forgetting would wipe every iPhone
      if (status === 410 || reason === 'Unregistered') return resolve('gone')
      if (reason === 'ExpiredProviderToken' || reason === 'InvalidProviderToken') apnsJwt = null
      console.error('[push] apns: ' + status + ' ' + reason)
      resolve('failed')
    })
    req.on('error', (e) => { console.error('[push] apns: ' + e.message); resolve('failed') })
    req.end(body)
  })
}
