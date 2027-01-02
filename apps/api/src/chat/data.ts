import { onCluster, publish } from './cluster'
import type { Payload, PayloadRequest, Where } from 'payload'
import type { EngineMatch } from '@oddsclub/shared/engine-types'
import { gradientColor } from '@oddsclub/shared/gradient'
import { isRoomLine, type RoomLine } from './line-rules'

/** A chat message as the browser receives it. `room` is the stored room ('lounge', a match id or 'dm:<memberId>'). */
export type WireMsg = {
  id: string
  by: string | null
  text: string
  ts: number
  /** when its author wrote it, on their phone (it may have waited for the network); ts is when it got here */
  sentAt?: number
  room: string
  reply: { id: string; by: string | null; text: string; kind?: MediaKind; thumb?: string; dur?: number } | null
  reactions: Record<string, Record<string, boolean>>
  image?: ChatImage
  voice?: ChatVoiceInfo
  video?: ChatVideo   // a video (≤ 2 min)
  doc?: ChatDoc       // a document (PDF, office file, text)
  preview?: LinkPreview   // the first link of the text, as the server fetched it
  expired?: MediaKind
  locked?: { kind: MediaKind; why: 'signin' | 'group' | 'team' | 'none' }   // media this viewer may not see
  nosave?: boolean   // saving turned off in this room
  mod?: boolean
  deleted?: boolean
  clientId?: string
  fwd?: boolean   // a forwarded copy (shows "Forwarded")
  edited?: number   // when its text was last changed (ms)
  pin?: number      // pinned at the top of its chat, since when (ms)
  up?: number   // last change of any field (ms, the document's updatedAt): the newest copy wins on the phone
  sticker?: string   // a sticker sent on its own (its address)
  cipher?: { v: 1; t: 'pre' | 'msg' | 'skm'; b: string; d?: string }   // end-to-end encrypted: the sealed message (text is empty)
  file?: { url: string; size?: number; kind?: string; sha256?: string }   // its encrypted attachment (the key is inside the sealed message; sha256 of the encrypted bytes)
  story?: { id: string; kind?: string; thumb?: string }   // an answer to a story
  call?: { id: string; kind: 'voice' | 'video'; status: string; duration?: number }   // a call in this private chat
  // a line about the chat itself. timer: disappearing messages set to s seconds (0: off); call: a group call (s: seconds talked)
  note?: { k: 'timer' | 'call'; s: number; id?: string; kind?: 'voice' | 'video'; live?: boolean; n?: number }
  sys?: RoomLine   // a line the group or channel writes about itself: who joined, its new name… (line-rules.ts). In the document it is `note` too
  exp?: number   // disappearing message: when it goes (ms)
  once?: { by: string[]; over?: boolean }   // a view-once photo: who opened it; over: its file is gone
  poll?: WirePoll   // a poll: `text` is the question (src/chat/polls.ts)
  lr?: { by: string; k: string; at: number }   // its latest reaction (the chat list shows it)
  ev?: MatchEvent   // a goal / card in a match room (posted by the API-Football sync)
  loc?: WirePlace   // a place (src/chat/cards.ts); `text`: its name and a map link, for older apps
  contact?: { uid: string }   // someone on TalkBie; `text`: their name
  gif?: WireGif   // a GIF; `text`: "GIF", for older apps
  invite?: WireInvite   // an invitation to a group or a channel (src/chat/invites.ts); `text`: words for older apps
}
/** A match event message (src/football/events.ts). k: goal · own (own goal) · pen (penalty) · yellow · red · red2 (second yellow). */
export type MatchEvent = {
  k: 'goal' | 'own' | 'pen' | 'yellow' | 'red' | 'red2'
  min: number; x?: number | null            // minute (+ added time)
  side: 'home' | 'away'; team: string       // the team API-Football credits the event to
  player?: string | null; assist?: string | null
  score?: [number, number] | null           // the score right after a goal (when known for sure)
  off?: boolean                             // a goal taken back (VAR / correction)
  key: string
}
export type MediaKind = 'photo' | 'voice' | 'video' | 'doc'
export type ChatImage = { url: string; w: number; h: number; thumb?: string; size?: number }
export type ChatVideo = { url: string; dur: number; w: number; h: number; thumb?: string; size?: number; sha256?: string }
export type ChatDoc = { url: string; name: string; mime: string; size?: number; sha256?: string }
export type LinkPreview = { url: string; title?: string; desc?: string; site?: string; image?: string; w?: number; h?: number }   // image: data URL, inside the message: nobody loads the page again; w × h: its size
export type ChatVoiceInfo = { url: string; dur: number; peaks: number[]; size?: number }
export type Profile = { name: string; username?: string; about?: string; color?: string; gradient?: string; avatarUrl?: string; staff?: boolean; badge?: { label: string; color: string }; pm?: 'everyone' | 'nobody' }   // pm: who may start a private chat with them (absent = ask first)

const relId = (x: unknown): string | null =>
  x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : null

export const isObjectId = (s: unknown): s is string => typeof s === 'string' && /^[a-f0-9]{24}$/i.test(s)

/** id → picture info for the messages that carry one (one query for the whole list). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
/** The pictures and voice messages of some messages (keys: picture id, 'v:' + voice id, 'f:' + encrypted file id,
 *  'a:' + video / document id). */
export async function imagesFor(payload: Payload, docs: any[], req?: PayloadRequest): Promise<Map<string, ChatImage | ChatVoiceInfo>> {
  const ids = [...new Set(docs.map((d) => relId(d.image)).filter(isObjectId))]
  const vids = [...new Set(docs.map((d) => relId(d.voice)).filter(isObjectId))]
  const fids = [...new Set(docs.map((d) => relId(d.file)).filter(isObjectId))]
  const aids = [...new Set(docs.map((d) => relId(d.attachment)).filter(isObjectId))]
  const out = new Map<string, ChatImage | ChatVoiceInfo>()
  if (ids.length) {
    const res = await payload.find({ collection: 'chat-images', where: { id: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, req })
    for (const i of res.docs) if (i.url) out.set(String(i.id), { url: i.url, w: i.width || 0, h: i.height || 0, thumb: i.thumb || undefined, size: i.filesize || undefined })
  }
  if (vids.length) {
    const res = await payload.find({ collection: 'chat-voice', where: { id: { in: vids } }, pagination: false, depth: 0, overrideAccess: true, req })
    for (const v of res.docs) if (v.url) out.set('v:' + String(v.id), { url: v.url, dur: Number(v.duration) || 0, peaks: Array.isArray(v.peaks) ? (v.peaks as number[]).slice(0, 64) : [], size: v.filesize || undefined })
  }
  if (fids.length) {
    const res = await payload.find({ collection: 'chat-files', where: { id: { in: fids } }, pagination: false, depth: 0, overrideAccess: true, req })
    for (const f of res.docs) if (f.url) out.set('f:' + String(f.id), { url: f.url, size: f.filesize || undefined, kind: f.kind || undefined, sha256: f.sha256 || undefined } as unknown as ChatImage)
  }
  if (aids.length) {
    const res = await payload.find({ collection: 'chat-attachments', where: { id: { in: aids } }, pagination: false, depth: 0, overrideAccess: true, req })
    for (const a of res.docs) {
      if (!a.url) continue
      const info = a.kind === 'video'
        ? { url: a.url, dur: Number(a.duration) || 0, w: a.width || 0, h: a.height || 0, thumb: a.thumb || undefined, size: a.filesize || undefined, sha256: a.sha256 || undefined, kind: 'video' }
        : { url: a.url, name: String(a.name || a.filename || 'file'), mime: String(a.mimeType || 'application/octet-stream'), size: a.filesize || undefined, sha256: a.sha256 || undefined, kind: 'doc' }
      out.set('a:' + String(a.id), info as unknown as ChatImage)
    }
  }
  return out
}

/** when a document was made, from its id (never "now": the date would change at every read) */
const madeAt = (id: string) => (/^[0-9a-f]{24}$/i.test(id) ? parseInt(id.slice(0, 8), 16) * 1000 : 0)

/** A poll as the apps get it (src/chat/polls.ts). `options` is absent when they are inside the sealed message. */
export type WirePoll = { options?: string[]; multi?: boolean; votes: Record<string, string> }
export function wirePoll(doc: { poll?: unknown; pollOptions?: unknown; pollVotes?: unknown }): WirePoll | undefined {
  const poll = doc.poll as { multi?: boolean } | null | undefined
  if (!poll || typeof poll !== 'object') return undefined
  let options: string[] | undefined
  try { const o = JSON.parse(String(doc.pollOptions || 'null')); if (Array.isArray(o)) options = o.map(String) } catch { /* unreadable: the question alone */ }
  const votes: Record<string, string> = {}
  if (doc.pollVotes && typeof doc.pollVotes === 'object') for (const [uid, v] of Object.entries(doc.pollVotes)) if (typeof v === 'string') votes[uid] = v
  return { ...(options ? { options } : {}), ...(poll.multi ? { multi: true } : {}), votes }
}

/** A place, a person or a GIF sent as a message (src/chat/cards.ts), kept as encrypted JSON in `card`. */
export type WirePlace = { lat: number; lng: number; acc?: number; name?: string }
/** A GIF: its address at KLIPY (src/chat/gifs.ts) */
export type WireGif = { url: string; w: number; h: number; title?: string }
/** The group or channel someone is invited to. Its name and colours as they were: for when it can't be seen any more. */
export type WireInvite = { id: string; name: string; kind: 'group' | 'channel'; gradient?: string }
export type Card = { loc?: WirePlace; contact?: { uid: string }; gif?: WireGif; invite?: WireInvite }
export function cardOf(doc: { card?: unknown }): Card {
  if (!doc.card) return {}
  try { const c = JSON.parse(String(doc.card)) as Card | null; return c && typeof c === 'object' ? c : {} } catch { return {} }   // unreadable: its text alone
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function toWire(doc: any, images?: Map<string, ChatImage | ChatVoiceInfo>): WireMsg {
  const imgId = relId(doc.image), voiceId = relId(doc.voice)
  const image = imgId && images ? (images.get(imgId) as ChatImage | undefined) : undefined
  const voice = voiceId && images ? (images.get('v:' + voiceId) as ChatVoiceInfo | undefined) : undefined
  const att = relId(doc.attachment) && images ? (images.get('a:' + relId(doc.attachment)) as unknown as (ChatVideo & ChatDoc & { kind: string }) | undefined) : undefined
  const r = doc.reply, rid = r && (r.msgId || r.id)
  const reply = rid ? { id: String(rid), by: r.by || relId(r.author), text: String(r.text || ''), ...(r.kind ? { kind: r.kind as MediaKind } : {}), ...(r.thumb ? { thumb: String(r.thumb) } : {}), ...(r.dur ? { dur: Number(r.dur) } : {}) } : null
  return {
    id: String(doc.id),
    by: relId(doc.author) || relId(doc.staffAuthor),
    text: String(doc.text || ''),
    ts: Date.parse(doc.createdAt) || madeAt(String(doc.id)),
    sentAt: doc.sentAt ? Date.parse(doc.sentAt) || undefined : undefined,
    room: String(doc.room || 'lounge'),
    reply,
    reactions: doc.reactions && typeof doc.reactions === 'object' ? doc.reactions : {},
    image,
    voice,
    video: att?.kind === 'video' ? { url: att.url, dur: att.dur, w: att.w, h: att.h, thumb: att.thumb, size: att.size, sha256: att.sha256 } : undefined,
    doc: att?.kind === 'doc' ? { url: att.url, name: att.name, mime: att.mime, size: att.size, sha256: att.sha256 } : undefined,
    preview: doc.preview && typeof doc.preview === 'object' && (doc.preview as LinkPreview).url ? (doc.preview as LinkPreview) : undefined,
    expired: doc.mediaExpired || undefined,
    mod: doc.isMod ? true : undefined,
    fwd: doc.forwarded ? true : undefined,
    edited: doc.editedAt ? Date.parse(doc.editedAt) || undefined : undefined,
    pin: doc.pinnedAt ? Date.parse(doc.pinnedAt) || undefined : undefined,
    up: doc.updatedAt ? Date.parse(doc.updatedAt) || undefined : undefined,
    sticker: typeof doc.sticker === 'string' && doc.sticker ? doc.sticker : undefined,
    cipher: doc.cipher && typeof doc.cipher === 'object' ? doc.cipher : undefined,
    file: relId(doc.file) && images ? (images.get('f:' + relId(doc.file)) as unknown as { url: string; size?: number } | undefined) : undefined,
    story: doc.story && typeof doc.story === 'object' ? doc.story : undefined,
    call: doc.call && typeof doc.call === 'object' ? doc.call : undefined,
    // (apart on the wire: app 1.0.6 words every `note` it doesn't know as a change of the disappearing messages)
    ...(doc.note && typeof doc.note === 'object' && doc.note.k ? (isRoomLine(doc.note.k) ? { sys: doc.note } : { note: doc.note }) : {}),
    exp: doc.expiresAt && !doc.deleted ? Date.parse(doc.expiresAt) || undefined : undefined,
    once: doc.once ? { by: Array.isArray(doc.onceBy) ? doc.onceBy.map(String) : [], ...(doc.onceUntil ? {} : { over: true }) } : undefined,
    poll: doc.deleted ? undefined : wirePoll(doc),
    ...(doc.deleted ? {} : cardOf(doc)),
    lr: doc.lastReact && typeof doc.lastReact === 'object' && doc.lastReact.by && doc.lastReact.k ? { by: String(doc.lastReact.by), k: String(doc.lastReact.k), at: Number(doc.lastReact.at) || 0 } : undefined,
    deleted: doc.deleted ? true : undefined,
    clientId: doc.clientId || undefined,
    ev: doc.event && typeof doc.event === 'object' && (doc.event as MatchEvent).k ? (doc.event as MatchEvent) : undefined,
  }
}

/* ---------- small TTL caches (settings change rarely; hooks clear them when needed) ---------- */
const g = globalThis as unknown as { __ocChatCache?: Map<string, { at: number; v: unknown }> }
const cache = g.__ocChatCache || (g.__ocChatCache = new Map())
/** Forget cached values (after the back office saves settings). No key = everything. */
const clearLocal = (key?: string | null) => { if (key) cache.delete(key); else cache.clear() }
export function clearChatCache(key?: string) {
  clearLocal(key)
  publish('cache', key ?? null)   // the other processes too
}
onCluster<string | null>('cache', clearLocal)

export async function cached<T>(key: string, ms: number, fn: () => Promise<T>): Promise<T> {
  const hit = cache.get(key)
  if (hit && Date.now() - hit.at < ms) return hit.v as T
  const v = await fn()
  cache.set(key, { at: Date.now(), v })
  return v
}

export type ChatConfig = { slowMs: number; maxLength: number; banned: string[]; agentName: string; loungeTeamOnly: boolean; pmPictures: boolean; pmVoice: boolean; pmForward: boolean }
export function chatConfig(payload: Payload): Promise<ChatConfig> {
  return cached('config', 30_000, async () => {
    const [chat, site] = await Promise.all([
      payload.findGlobal({ slug: 'chat-settings', depth: 0 }),
      payload.findGlobal({ slug: 'site-settings', depth: 0 }),
    ])
    return {
      slowMs: Math.max(0, Number(chat.slowModeSeconds ?? 0)) * 1000,
      maxLength: Number(chat.maxLength ?? 400),
      banned: (chat.bannedWords || []).map((w) => w.word).filter(Boolean),
      agentName: site.agentName || '',
      loungeTeamOnly: chat.lounge?.postBy === 'team',
      // private chats between members (Chat settings → Private chats)
      pmPictures: chat.privateChats?.pictures !== false,
      pmVoice: chat.privateChats?.voice !== false,
      pmForward: chat.privateChats?.forward !== false,
    }
  })
}

/** Public profile of each chat id (members, staff = back-office users). Unknown ids are left out. */
export async function profilesFor(payload: Payload, ids: (string | null | undefined)[], req?: PayloadRequest): Promise<Record<string, Profile>> {
  const want = [...new Set(ids.filter(isObjectId))]
  const out: Record<string, Profile> = {}
  if (!want.length) return out
  const [members, staff, cfg] = await Promise.all([
    payload.find({ collection: 'members', where: { id: { in: want } }, pagination: false, depth: 1, overrideAccess: true, req }),
    payload.find({ collection: 'users', where: { id: { in: want } }, pagination: false, depth: 1, overrideAccess: true, req }),
    chatConfig(payload),
  ])
  for (const m of members.docs) {
    const av = m.avatar && typeof m.avatar === 'object' ? m.avatar.url : null
    const pr = await permsOf(payload, m.memberRole)
    out[String(m.id)] = { name: m.displayName, ...(m.username ? { username: m.username } : {}), ...(m.about ? { about: m.about } : {}), color: m.color || undefined, gradient: m.avatarGradient || undefined, avatarUrl: av || undefined, ...(m.pmPolicy === 'everyone' || m.pmPolicy === 'nobody' ? { pm: m.pmPolicy } : {}), ...(pr.showBadge ? { badge: { label: pr.role, color: pr.color } } : {}) }
  }
  for (const u of staff.docs) {
    const av = u.chatAvatar && typeof u.chatAvatar === 'object' ? u.chatAvatar.url : null
    out[String(u.id)] = { name: u.name || cfg.agentName || 'TalkBie team', staff: true, gradient: u.chatGradient || undefined, color: gradientColor(u.chatGradient), avatarUrl: av || undefined }
  }
  return out
}

/** Members who can't post right now (muted or banned) → { memberId: true }. */
export async function mutedMap(payload: Payload, req?: PayloadRequest): Promise<Record<string, true>> {
  const res = await payload.find({
    collection: 'members',
    where: { status: { in: ['muted', 'banned'] } },
    pagination: false,
    depth: 0,
    overrideAccess: true,
    select: { status: true, mutedUntil: true },
    req,
  })
  const now = Date.now()
  const out: Record<string, true> = {}
  for (const m of res.docs) {
    if (m.status === 'muted' && m.mutedUntil && Date.parse(m.mutedUntil) < now) continue // mute expired
    out[String(m.id)] = true
  }
  return out
}

/** Open report count per message (for staff). */
export async function reportCounts(payload: Payload, req?: PayloadRequest): Promise<Record<string, number>> {
  const res = await payload.find({ collection: 'chat-reports', where: { status: { equals: 'open' } }, pagination: false, depth: 0, overrideAccess: true, select: { message: true }, req })
  const out: Record<string, number> = {}
  for (const r of res.docs) {
    const id = relId(r.message)
    if (id) out[id] = (out[id] || 0) + 1
  }
  return out
}

/** Message ids this member already reported. */
export async function myReports(payload: Payload, memberId: string, req?: PayloadRequest): Promise<string[]> {
  const res = await payload.find({ collection: 'chat-reports', where: { reporter: { equals: memberId } }, pagination: false, depth: 0, overrideAccess: true, select: { message: true }, req })
  return res.docs.map((r) => relId(r.message)).filter((x): x is string => !!x)
}

export type ThreadInfo = { lastTs: number; lastText: string; lastBy: string | null; lastSeen: number; photo?: boolean; voice?: boolean }

/** Direct chats with the partner team, one per member (for staff). Built from the latest DM messages. */
export async function threadsFor(payload: Payload): Promise<Record<string, ThreadInfo>> {
  const res = await payload.find({
    collection: 'chat-messages',
    where: { and: [{ room: { like: 'dm:' } }, { deleted: { not_equals: true } }] },
    sort: '-createdAt',
    limit: 2000,
    depth: 0,
    overrideAccess: true,
  })
  const out: Record<string, ThreadInfo> = {}
  for (const d of res.docs) {
    const uid = String(d.room).slice(3)
    if (!isObjectId(uid) || out[uid]) continue
    const w = toWire(d)
    out[uid] = { lastTs: w.ts, lastText: w.text.slice(0, 140), lastBy: w.by, lastSeen: 0, photo: !w.text && !!relId(d.image), voice: !w.text && !!relId(d.voice) }
  }
  const ids = Object.keys(out)
  if (ids.length) {
    const ms = await payload.find({ collection: 'members', where: { id: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { lastSeenAt: true } })
    for (const m of ms.docs) if (out[String(m.id)]) out[String(m.id)].lastSeen = m.lastSeenAt ? Date.parse(m.lastSeenAt) : 0
  }
  return out
}

/** The staff member members see in their direct chat: whoever from the team was in the chat most recently. */
export async function agentInfo(payload: Payload) {
  const res = await payload.find({
    collection: 'users',
    where: { and: [{ chatLastSeenAt: { exists: true } }, { roles: { in: ['owner', 'moderator'] } }] },
    sort: '-chatLastSeenAt',
    limit: 1,
    depth: 0,
    overrideAccess: true,
  })
  const u = res.docs[0]
  if (!u) return null
  const p = await profilesFor(payload, [String(u.id)])
  return { uid: String(u.id), lastSeen: u.chatLastSeenAt ? Date.parse(u.chatLastSeenAt) : 0, profile: p[String(u.id)] }
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function toEngineMatch(m: any): EngineMatch {
  return {
    id: String(m.id),
    sport: m.sport,
    league: m.league || undefined,
    home: m.home,
    away: m.away,
    status: m.status,
    minute: m.minute ?? null,
    hs: m.scoreHome ?? null,
    as: m.scoreAway ?? null,
    o1: m.oddsHome ?? null,
    ox: m.oddsDraw ?? null,
    o2: m.oddsAway ?? null,
    startsAt: m.startsAt || null,
    // API-Football matches: team logos, and the period code (HT shows "Half time")
    hl: m.homeLogo || undefined,
    al: m.awayLogo || undefined,
    ph: m.source === 'api' && m.period ? m.period : undefined,
    co: m.country || undefined,      // country (All matches page filter)
    ll: m.leagueLogo || undefined,   // competition logo
    ...(m.source === 'api' && m.apiId ? { dt: 1 as const } : {}),   // API-Football match: "Match stats" (statistics / line-ups, fetched when opened)
    ...(m.preOddsHome != null || m.preOddsAway != null ? { p1: m.preOddsHome ?? null, px: m.preOddsDraw ?? null, p2: m.preOddsAway ?? null } : {}),   // odds before kick-off
  }
}

const STATUS_RANK: Record<string, number> = { live: 0, upcoming: 1, ft: 2 }
/** On the board (and so with an open chat room): switched on by the team, not hidden by the API-Football sync, and not
 *  finished. A finished match leaves the board and the chat at the final whistle: it's only in the history (Results page,
 *  back office → Matches → History). */
export const ON_BOARD: Where = { and: [{ active: { equals: true } }, { syncHidden: { not_equals: true } }, { status: { not_equals: 'ft' } }] }
export const onBoard = (m: { active?: boolean | null; syncHidden?: boolean | null; status?: string | null }) => !!m.active && !m.syncHidden && m.status !== 'ft'
/** The board: the team's order first, then live → upcoming (soonest first) → finished. */
export async function activeMatches(payload: Payload, req?: PayloadRequest): Promise<EngineMatch[]> {
  const res = await payload.find({ collection: 'matches', where: ON_BOARD, sort: 'order', pagination: false, depth: 0, overrideAccess: true, req, select: { details: false } })   // (details: Results page only)
  const t = (m: { startsAt?: string | null }) => (m.startsAt ? Date.parse(m.startsAt) : Infinity)
  const docs = [...res.docs].sort((a, b) => (a.order ?? 0) - (b.order ?? 0) || STATUS_RANK[a.status] - STATUS_RANK[b.status] || (a.status === 'ft' ? t(b) - t(a) : t(a) - t(b)))
  return docs.map(toEngineMatch)
}

/* ---------- member roles (rights in the chat) ---------- */
export type Perms = {
  roleId: string | null; role: string; color: string
  createGroups: boolean; createChannels: boolean; maxRooms: number; sendPictures: boolean; privateChats: boolean; showBadge: boolean
}
const BASIC: Perms = { roleId: null, role: 'Member', color: '#3E63DD', createGroups: false, createChannels: false, maxRooms: 0, sendPictures: false, privateChats: true, showBadge: false }
export const STAFF_PERMS: Perms = { roleId: null, role: 'Team', color: '#3E63DD', createGroups: true, createChannels: true, maxRooms: 1000, sendPictures: true, privateChats: false, showBadge: false }

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function toPerms(r: any): Perms {
  return {
    roleId: String(r.id), role: r.name, color: r.color || '#3E63DD',
    createGroups: !!r.createGroups, createChannels: !!r.createChannels, maxRooms: Number(r.maxRooms ?? 3),
    sendPictures: !!r.sendPictures, privateChats: r.privateChats !== false, showBadge: !!r.showBadge,
  }
}
/** All roles (cached 30 s; cleared when a role changes). */
export function rolesTable(payload: Payload) {
  return cached('roles', 30_000, async () => {
    const res = await payload.find({ collection: 'member-roles', pagination: false, depth: 0, overrideAccess: true })
    const byId = new Map(res.docs.map((r) => [String(r.id), toPerms(r)]))
    const def = res.docs.find((r) => r.isDefault)
    return { byId, def: def ? toPerms(def) : BASIC }
  })
}
/** The rights of one member (their role, else the default role). */
export async function permsOf(payload: Payload, memberRole: unknown): Promise<Perms> {
  const t = await rolesTable(payload)
  const id = memberRole && typeof memberRole === 'object' && 'id' in memberRole ? String((memberRole as { id: unknown }).id) : memberRole ? String(memberRole) : null
  return (id && t.byId.get(id)) || t.def
}
