/*
 * Notifications of new messages when the chat isn't on screen (Web Push).
 *
 * A signed-in person turns them on in the chat; their browser gives a subscription (endpoint + keys) that is stored in
 * `push-subscriptions`. When a message is saved, `pushForMessage` works out who should hear about it, skips anyone who is
 * looking at that conversation right now, and sends each of their devices a small encrypted message through the
 * browser's push service. The service worker (public/sw.js) shows it and opens the conversation on tap.
 *
 * Who is notified:
 *  - private chat → the other person
 *  - help chat → a member's message goes to every team account that turned notifications on; a team reply goes to the member
 *  - group / channel → its members, unless they muted that group
 *  - a reply to your message, anywhere (also the lounge and match rooms) → you
 * The lounge and match rooms otherwise never notify (too busy).
 *
 * Browsers need VAPID_PUBLIC_KEY + VAPID_PRIVATE_KEY (see docs/NOTIFICATIONS.md). Without them nothing is sent to browsers
 * and the website hides the "Turn on notifications" button.
 * The mobile app's devices (rows with channel expo / fcm / apns) are delivered by push-native.ts, each when its own
 * settings are there; who is notified and the text are the same.
 */
import { createRequire } from 'module'
import type { Payload } from 'payload'
import { hasRole } from '../access'
import { siteUrl } from '../lib/brand'
import { chatConfig, isObjectId, profilesFor } from './data'
import { groupIdOf, memberUids, posterUids } from './groups'
import { peersList } from './hub'
import { pmMembers } from './pm'
import { nativeKinds, send as sendNative, voipOn, type Face, type NativeKind } from './push-native'

export type PushKind = 'member' | 'staff'
type Target = { kind: PushKind; uid: string; room: string; reply?: boolean }   // room: the conversation as that person's chat names it

/* `web-push` is loaded when first needed (not imported at the top): if the package is missing, notifications are just
   off — the chat keeps working. */
type WebPush = {
  setVapidDetails: (subject: string, pub: string, priv: string) => void
  sendNotification: (sub: { endpoint: string; keys: { p256dh: string; auth: string } }, payload: string, opts?: { TTL?: number; urgency?: string }) => Promise<unknown>
}
let webpush: WebPush | null = null
function loadLib(): WebPush | null {
  if (webpush) return webpush
  try { webpush = createRequire(import.meta.url)('web-push') as WebPush } catch { console.error('[push] the "web-push" package is not installed (pnpm add web-push): notifications are off'); webpush = null }
  return webpush
}

let ready: boolean | null = null
/** The public half of the VAPID key pair (the browser needs it to subscribe), or null when notifications aren't set up. */
export function pushPublicKey(): string | null {
  return setup() ? (process.env.VAPID_PUBLIC_KEY as string) : null
}
function setup() {
  if (ready !== null) return ready
  const pub = process.env.VAPID_PUBLIC_KEY, priv = process.env.VAPID_PRIVATE_KEY
  if (!pub || !priv) return (ready = false)
  const lib = loadLib(); if (!lib) return (ready = false)
  // who runs this server, for the push services (must be an https:// address or a mailto:)
  const site = siteUrl()
  const subject = process.env.VAPID_SUBJECT || (site.startsWith('https://') ? site : 'mailto:noreply@' + (new URL(site).hostname || 'localhost'))
  try { lib.setVapidDetails(subject, pub, priv); ready = true } catch (e) { console.error('[push] VAPID keys rejected: ' + (e as Error).message); ready = false }
  return ready
}

const dicts = new Map<string, { at: number; d: Record<string, string> }>()
async function dict(locale: string) {
  const c = dicts.get(locale); if (c && Date.now() - c.at < 60_000) return c.d
  const { getDictionary, getLanguages } = await import('../i18n/data')   // (loaded here: that module imports this one)
  const langs = await getLanguages(), def = langs.find((l) => l.isDefault)?.code || 'en'
  const d = await getDictionary(langs.some((l) => l.code === locale) ? locale : def, def)
  dicts.set(locale, { at: Date.now(), d }); return d
}
const fill = (s: string, v: Record<string, string>) => s.replace(/\{(\w+)\}/g, (m, n) => (v[n] != null ? v[n] : m))

/** someone has this conversation open and on screen right now (any tab): no notification for them */
function watching(uid: string, room: string) {
  return peersList().some((p) => p.by === uid && p.presence.room === room)
}

/** the conversation's address in the chat, for the notification's tap */
function chatPath(locale: string, room: string, uid: string) {
  const base = '/' + locale + '/chat'
  if (room === 'support') return base + '/team-' + uid
  return base + '/' + encodeURIComponent(room.replace(/^(sup|pm|g):/, '$1-'))
}

/** a picture's address as a phone can open it from anywhere (the API gives its own files without the host) */
function whole(url: string | null | undefined) {
  if (!url || !url.startsWith('/')) return url || undefined
  const base = (process.env.API_PUBLIC_URL || process.env.NEXT_PUBLIC_SERVER_URL || '').replace(/\/+$/, '')
  if (!base && !noBase) { noBase = true; console.error('[push] NEXT_PUBLIC_SERVER_URL is not set: message notifications show initials instead of photos') }
  return base + url   // (without it: the app puts its own server's address before a call's picture)
}
let noBase = false
/** the picture of a person (member or team) */
async function faceOf(payload: Payload, uid: string): Promise<Face> {
  const p = (await profilesFor(payload, [uid]).catch((e) => { console.error('[push] the picture of who writes or calls: ' + (e as Error).message); return {} as Awaited<ReturnType<typeof profilesFor>> }))[uid]
  return { pic: whole(p?.avatarUrl), tint: p?.gradient }
}

type Msg = { room: string; authorKind: 'member' | 'staff'; authorUid: string; authorName: string; text: string; kind: 'text' | 'photo' | 'voice' | 'video' | 'doc' | 'sticker' | 'poll' | 'location' | 'contact' | 'gif' | 'invite' | 'inviteChannel' | 'e2ee' | 'call'; replyTo?: string | null; id: string; expiresAt?: number | null }

/** The phone services this server can deliver to (for the app's GET /chat-api/config). */
export function nativePush(): NativeKind[] {
  return nativeKinds()
}

/** Called after a message is saved. Never throws, never slows the sender down. */
export function pushForMessage(payload: Payload, m: Msg) {
  if (!setup() && !nativeKinds().length) return
  run(payload, m).catch((e) => console.error('[push] ' + (e as Error).message))
}

async function run(payload: Payload, m: Msg) {
  const targets: Target[] = []
  const add = (t: Target) => { if (t.uid && !(t.kind === m.authorKind && t.uid === m.authorUid) && !targets.some((x) => x.kind === t.kind && x.uid === t.uid)) targets.push(t) }
  const title = m.authorName
  let groupName = '', groupTint: string | undefined
  const gid = groupIdOf(m.room)

  if (m.room.startsWith('pm:')) {
    const pair = pmMembers(m.room)
    if (pair) for (const u of pair) add({ kind: 'member', uid: u, room: 'pm:' + m.authorUid })
  } else if (m.room.startsWith('dm:')) {
    const member = m.room.slice(3)
    if (m.authorKind === 'staff') add({ kind: 'member', uid: member, room: 'support' })
    else {
      // the team: every team account with notifications on (team accounts are few)
      const subs = await payload.find({ collection: 'push-subscriptions', where: { kind: { equals: 'staff' } }, pagination: false, depth: 0, overrideAccess: true, select: { uid: true } })
      const uids = [...new Set(subs.docs.map((s) => String(s.uid)))]
      if (uids.length) {
        const users = await payload.find({ collection: 'users', where: { id: { in: uids } }, pagination: false, depth: 0, overrideAccess: true, select: { roles: true } })
        for (const u of users.docs) if (hasRole({ ...u, collection: 'users' } as never, 'moderator')) add({ kind: 'staff', uid: String(u.id), room: 'sup:' + member })
      }
    }
  } else if (gid) {
    const room = await payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, select: { name: true, active: true, gradient: true } })
    if (!room || room.active === false) return
    groupName = String(room.name || '')
    groupTint = room.gradient || undefined
    for (const u of await memberUids(payload, gid)) add({ kind: 'member', uid: u, room: m.room })
  }
  // a reply to your message, in any room
  if (m.replyTo && isObjectId(m.replyTo)) {
    const browserRoom = m.room.startsWith('dm:') || m.room.startsWith('pm:') ? null : m.room   // (private ones are covered above)
    if (browserRoom) {
      const isMember = await payload.count({ collection: 'members', where: { id: { equals: m.replyTo } }, overrideAccess: true })
      const t: Target = { kind: isMember.totalDocs ? 'member' : 'staff', uid: m.replyTo, room: browserRoom, reply: true }
      const existing = targets.find((x) => x.kind === t.kind && x.uid === t.uid)
      if (existing) existing.reply = true; else add(t)
    }
  }
  const who = targets.filter((t) => !watching(t.uid, t.room))
  if (!who.length) return

  // their settings (text on the lock screen, muted groups) and devices
  const prefs = new Map<string, { preview: boolean; muted: string[] }>()
  for (const kind of ['member', 'staff'] as const) {
    const ids = who.filter((t) => t.kind === kind).map((t) => t.uid)
    if (!ids.length) continue
    const res = await payload.find({ collection: kind === 'member' ? 'members' : 'users', where: { id: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { pushPreview: true, pushMuted: true } })
    for (const d of res.docs as { id: string | number; pushPreview?: boolean | null; pushMuted?: unknown }[]) prefs.set(kind + ':' + d.id, { preview: d.pushPreview !== false, muted: Array.isArray(d.pushMuted) ? (d.pushMuted as string[]) : [] })
  }
  const subs = await payload.find({ collection: 'push-subscriptions', where: { uid: { in: who.map((t) => t.uid) } }, pagination: false, depth: 0, overrideAccess: true })
  // who may answer from the notification (phones only): not in a channel I only read, nor in a lounge kept for the team
  const phones = subs.docs.some((s) => (s.channel || 'web') !== 'web')
  const posters = gid && phones ? await posterUids(payload, gid) : null
  const loungeClosed = phones && m.room === 'lounge' && (await chatConfig(payload)).loungeTeamOnly
  const mayReply = (t: Target) => t.kind === 'staff' || (posters ? posters.has(t.uid) : !loungeClosed)
  const face = phones ? await faceOf(payload, m.authorUid) : {}
  const icon = '/brand/icon/192'
  await Promise.all(subs.docs.map(async (s) => {
    const t = who.find((x) => x.uid === String(s.uid) && x.kind === s.kind); if (!t) return
    const pref = prefs.get(t.kind + ':' + t.uid) || { preview: true, muted: [] }
    if (gid && !t.reply && pref.muted.includes(m.room)) return   // muted group (a reply to them still gets through)
    const locale = s.locale || 'en', d = await dict(locale)
    // a sealed message: the server can't read it; an Android phone opens it itself and shows its text (Notices.kt)
    const what = m.kind === 'e2ee' ? (d['push.e2ee'] || 'New message') : m.kind === 'call' ? m.text : m.kind === 'photo' ? (d['push.photo'] || '📷 Photo') : m.kind === 'voice' ? (d['push.voice'] || '🎤 Voice message') : m.kind === 'video' ? (d['push.video'] || '🎬 Video') : m.kind === 'doc' ? (d['push.doc'] || '📄 Document') : m.kind === 'sticker' ? (d['push.sticker'] || 'Sticker') : m.kind === 'poll' ? (d['push.poll'] || '📊 Poll') : m.kind === 'location' ? (d['push.location'] || '📍 Location') : m.kind === 'contact' ? (d['push.contact'] || '👤 Contact') : m.kind === 'gif' ? (d['push.gif'] || '🎞️ GIF') : m.kind === 'invite' ? (d['push.invite'] || '👥 Group invitation') : m.kind === 'inviteChannel' ? (d['push.invite.channel'] || '📢 Channel invitation') : m.text
    const said = m.kind === 'text' || m.kind === 'e2ee' || m.kind === 'call' ? (m.kind === 'text' ? m.text : what) : what + (m.text ? ' · ' + m.text : '')
    let head = title, body = said
    if (t.reply && !gid && !m.room.startsWith('pm:') && !m.room.startsWith('dm:')) head = fill(d['push.replied'] || '{name} replied to you', { name: m.authorName })
    else if (gid) { head = groupName; body = m.authorName + ': ' + said }
    else if (t.kind === 'staff' && m.room.startsWith('dm:')) head = fill(d['push.helpFrom'] || 'Help chat · {name}', { name: m.authorName })
    if (!pref.preview) body = d['push.hidden'] || 'New message'
    const data = { title: head.slice(0, 80), body: body.slice(0, 180), tag: t.room, url: chatPath(locale, t.room, t.uid), icon, ts: Date.now(), id: m.id }
    const channel = s.channel || 'web'
    if (channel !== 'web') {
      // the mobile app: `room` is the conversation as the app names it (support, pm:<id>, g:<id>, sup:<id>, lounge, <match>)
      const msg = {
        who: pref.preview ? m.authorName : '', said: (pref.preview ? said : data.body).slice(0, 180), reply: mayReply(t), draws: !!s.draws, ...(m.expiresAt ? { expiresAt: m.expiresAt } : {}),
        sealed: m.kind === 'e2ee' && pref.preview, ...(pref.preview || !gid ? { face } : {}), ...(gid ? { roomFace: { tint: groupTint } } : {}),
        words: { reply: d['chat.reply'] || 'Reply', hint: d['push.replyHint'] || 'Write a reply', me: d['push.me'] || 'You', channel: d['push.channel'] || 'Messages', failed: d['push.notSent'] || 'Not sent' },
      }
      const r = await sendNative(channel as NativeKind, String(s.token || ''), { title: data.title, body: data.body, tag: t.room, data: { kind: 'msg', room: t.room, id: m.id, url: data.url }, msg })
      if (r === 'gone') await payload.delete({ collection: 'push-subscriptions', id: s.id, overrideAccess: true }).catch(() => {})
      return
    }
    if (!setup()) return
    try {
      await (webpush as WebPush).sendNotification({ endpoint: String(s.endpoint), keys: { p256dh: String(s.p256dh), auth: String(s.auth) } }, JSON.stringify(data), { TTL: 24 * 3600, urgency: 'high' })
    } catch (e) {
      const code = (e as { statusCode?: number }).statusCode
      // the browser dropped this subscription (uninstalled, notifications turned off, expired): forget it
      if (code === 404 || code === 410) await payload.delete({ collection: 'push-subscriptions', id: s.id, overrideAccess: true }).catch(() => {})
      else console.error('[push] send failed (' + (code || 'network') + ')')
    }
  }))
}

/**
 * A note to every device of one member (native and browsers), outside the message rules above: sign-in codes, incoming
 * calls, security alerts, chat requests, invitations. `face`: whose picture goes with it (an Android app that draws such a
 * note itself, `notes`, shows it; an iPhone can't yet). `device`: only that one of their devices. `call`: an incoming call (phones: high priority, data only; iPhones a VoIP push when set up).
 * Never throws.
 */
export async function pushToMember(payload: Payload, uid: string, note0: { title: string; body: string; tag: string; data: Record<string, string>; call?: boolean; face?: string; i18n?: { key: string; vars: Record<string, string> } }, device?: string) {
  try {
    const subs = await payload.find({ collection: 'push-subscriptions', where: { and: [{ kind: { equals: 'member' } }, { uid: { equals: uid } }, ...(device ? [{ or: [{ device: { equals: device } }, { device: { exists: false } }] }] : [])] }, pagination: false, depth: 0, overrideAccess: true })
    // the ring shows who calls: their photo, else their initials on their colours (a group: its colours, given by group-calls.ts)
    // (`face`: who it is when `from` doesn't say it: somebody adds them to a call)
    const face = note0.face || note0.data.from
    const drawn = (s: { notes?: boolean | null }) => !note0.call && !!note0.face && !!s.notes
    const { pic, tint } = isObjectId(face) && (note0.call ? subs.docs.length : subs.docs.some(drawn)) ? await faceOf(payload, face) : {}
    if (note0.call) {
      note0 = { ...note0, data: { ...note0.data, ...(pic ? { pic } : {}), ...(tint ? { tint } : {}) } }
    }
    await Promise.all(subs.docs.map(async (s) => {
      // i18n: the body in this device's language (body is the fallback)
      let note = note0.i18n ? { ...note0, body: fill((await dict(s.locale || 'en'))[note0.i18n.key] || note0.body, note0.i18n.vars) } : note0
      // a ringing phone shows its own Accept / Decline buttons (the app may be closed): their words in this phone's language
      if (note.call) { const d = await dict(s.locale || 'en'); note = { ...note, data: { ...note.data, accept: d['calls.accept'] || 'Accept', decline: d['calls.decline'] || 'Decline', missed: d[note.data.video === '1' ? 'calls.push.missedVideo' : 'calls.push.missedVoice'] || 'Missed call' } } }
      const channel = s.channel || 'web'
      if (channel !== 'web') {
        // an iPhone call rings through its VoIP token (CallKit) when it has one and the server sends VoIP pushes
        const voip = !!note.call && channel === 'apns' && !!s.voip && voipOn()
        const d = drawn(s) ? await dict(s.locale || 'en') : null
        const msg = d ? { who: note.title, said: note.body, reply: false, draws: true, face: { pic, tint }, words: { reply: '', hint: '', me: d['push.me'] || 'You', channel: d['push.channel'] || 'Messages', failed: '' } } : undefined
        const r = await sendNative(channel as NativeKind, voip ? String(s.voip) : String(s.token || ''), { ...note, voip, ...(msg ? { msg } : {}) })
        if (r === 'gone' && voip) { await payload.update({ collection: 'push-subscriptions', id: s.id, data: { voip: null }, overrideAccess: true }).catch(() => {}); return }
        if (r === 'gone') await payload.delete({ collection: 'push-subscriptions', id: s.id, overrideAccess: true }).catch(() => {})
        return
      }
      if (note.call || !setup()) return   // (browsers don't ring)
      try {
        await (webpush as WebPush).sendNotification({ endpoint: String(s.endpoint), keys: { p256dh: String(s.p256dh), auth: String(s.auth) } }, JSON.stringify({ title: note.title, body: note.body, tag: note.tag, icon: '/brand/icon/192', ts: Date.now(), ...note.data }), { TTL: 600, urgency: 'high' })
      } catch (e) {
        const code = (e as { statusCode?: number }).statusCode
        if (code === 404 || code === 410) await payload.delete({ collection: 'push-subscriptions', id: s.id, overrideAccess: true }).catch(() => {})
      }
    }))
  } catch (e) {
    console.error('[push] ' + (e as Error).message)
  }
}

/**
 * A silent "something changed, sync" signal to the phones of some members (nothing is shown; browsers get nothing:
 * they hear the live stream; `notDevice`: this one doesn't get it). Used for stories and calls answered elsewhere. At most `max` members, in the background; never throws.
 */
export function pushSignal(payload: Payload, uids: string[], data: Record<string, string>, max = 500, notDevice?: string) {
  const list = [...new Set(uids)].slice(0, max)
  if (!list.length || !nativeKinds().length) return
  ;(async () => {
    const subs = await payload.find({ collection: 'push-subscriptions', where: { and: [{ kind: { equals: 'member' } }, { uid: { in: list } }, { channel: { in: ['expo', 'fcm', 'apns', 'test'] } }] }, pagination: false, depth: 0, overrideAccess: true })
    await Promise.all(subs.docs.filter((s) => !notDevice || s.device !== notDevice).map(async (s) => {
      const r = await sendNative(s.channel as NativeKind, String(s.token || ''), { title: '', body: '', tag: 'sync-' + (data.kind || 'x'), data, silent: true })
      if (r === 'gone') await payload.delete({ collection: 'push-subscriptions', id: s.id, overrideAccess: true }).catch(() => {})
    }))
  })().catch((e) => console.error('[push] signal: ' + (e as Error).message))
}
