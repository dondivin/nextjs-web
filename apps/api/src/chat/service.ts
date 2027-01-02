import { reactionKey } from './emoji'
import { createHash, randomBytes, timingSafeEqual } from 'crypto'
import { createLocalReq, logoutOperation, refreshOperation, type Payload, type Where } from 'payload'
import { hasRole } from '../access'
import { getDictionary, getLanguages } from '../i18n/data'
import { en } from '../i18n/strings'
import { roomKey } from '@oddsclub/shared/room-key'
import type { Member, User } from '../payload-types'
import { isGradient, randomGradient } from '@oddsclub/shared/gradient'
import { findPair, pmMembers, pmRoom, relationsOf, relView, pairKey } from './pm'
import { joinedGroups, lockWire, mediaPolicy, roomMedia } from './media-policy'
import { groupIdOf, groupRoom, mayLink, memberUids, participantUids, postsBy, roomAccess, roomSize, roomsFor, setMembership, setRoomAdmin, teamCreatorOf } from './groups'
import { linesWhere } from './line-rules'
import { letIn, roomChanged, roomLine, takeOut } from './room-lines'
import { AvatarError, dropMedia, prepareChatImage, prepareSticker, storeAvatar } from './avatar'
import { shredRoom } from './crypto'
import { answersOf, cleanAnswers, cleanQuestions, questionsOf, QuestionError } from './questions'
import { cleanWords, hitsWord, roomWords } from './words'
import { teamList } from './teams'
import { currentSeq } from './sync'
import { afterPasswordSignIn, deviceSignedOut, passwordSignInAllowed, touchDevice } from './auth'
import { dropTranslations } from './translate'
import { cipherOf, E2EE_GROUP_MAX, isSealed, sealedBy, sendSealed, type Cipher } from './e2ee'
import { deviceOfSid } from './devices'
import { pushForMessage, pushPublicKey } from './push'
import { ONCE_DAYS, timerOf } from './timers'
import { sendPoll } from './polls'
import { needPictures, sendCard } from './cards'
import { mayInvite, tellInvited } from './invites'
import { previewForSend } from './preview'
import { unsafeIn } from './link-safety'
import { hasLink, holdsLink, withoutLinks } from './links'
import { tellRequested } from './request-notice'
import { nativeKinds, validToken, type NativeKind } from './push-native'
import { endRoomCall, liveGroupCalls } from './group-calls'
import { albumOf, broadcast, lastPostAt, noteAlbumPhoto, notePost, peersFor, setPresence, type Viewer } from './hub'
import { cleanUsername, usernameTaken } from './username'
import {
  type Card,
  cardOf, agentInfo, cached, chatConfig, imagesFor, isObjectId, mutedMap, ON_BOARD, onBoard, permsOf, STAFF_PERMS, type Perms, myReports, profilesFor, reportCounts, threadsFor, toWire, type ChatConfig,
} from './data'

/** Thrown by actions; `message` is already in the visitor's language and is shown as a toast. */
export class ChatError extends Error {
  constructor(message: string, public status = 400) {
    super(message)
  }
}

export type Ctx = { payload: Payload; viewer: Viewer; member: Member | null; staff: User | null; perms: Perms; t: (k: string, v?: Record<string, string | number>) => string; auth?: Record<string, string>; sid?: string }

const ROOM_RE = /^(lounge|support|(sup|pm|g):[a-f0-9]{24}|[a-f0-9]{24})$/i

/* ---------- who is asking ---------- */
export async function dictionary(payload: Payload, locale: string) {
  return cached('dict:' + locale, 60_000, async () => {
    const langs = await getLanguages()
    const def = langs.find((l) => l.isDefault)?.code || 'en'
    return getDictionary(langs.some((l) => l.code === locale) ? locale : def, def)
  })
}

export async function context(payload: Payload, headers: Headers, locale: string): Promise<Ctx> {
  const dict = await dictionary(payload, locale)
  const t = (k: string, v?: Record<string, string | number>) => (dict[k] || k).replace(/\{(\w+)\}/g, (m, n) => (v && v[n] != null ? String(v[n]) : m))
  type Authed = (Member & { collection: 'members' }) | (User & { collection: 'users' }) | null
  let user: Authed = null
  try {
    user = (await payload.auth({ headers })).user as Authed
  } catch {}
  // how this person signed in (website: cookie, app: Authorization header), so forwarding a picture fetches it as them
  const auth: Record<string, string> = {}
  for (const h of ['cookie', 'authorization']) { const v = headers.get(h); if (v) auth[h] = v }
  if (user?.collection === 'users' && hasRole(user, 'moderator')) return { payload, t, viewer: { kind: 'staff', uid: String(user.id) }, member: null, staff: user, perms: STAFF_PERMS, auth }
  // sid: this sign-in's session (src/chat/auth.ts finds the device by it)
  if (user?.collection === 'members') return { payload, t, viewer: { kind: 'member', uid: String(user.id) }, member: user, staff: null, perms: await permsOf(payload, user.memberRole), auth, sid: (user as { _sid?: string })._sid }
  return { payload, t, viewer: { kind: 'anon', uid: null }, member: null, staff: null, perms: { ...STAFF_PERMS, createGroups: false, createChannels: false, maxRooms: 0, sendPictures: false, privateChats: false } }
}

function isMuted(m: Member | null) {
  if (!m) return false
  if (m.status === 'banned') return true
  return m.status === 'muted' && (!m.mutedUntil || Date.parse(m.mutedUntil) > Date.now())
}

/* ---------- first event of every stream: everything the chat needs to draw ---------- */
/** Messages per page: what a conversation gets when the chat connects, and each "older" page (scrolling up). */
export const PAGE = 40
/** The newest PAGE messages of one stored room (optionally before a time), newest last. */
async function latest(payload: Payload, room: string, before?: number, lines?: Where | null) {
  const where = { and: [{ room: { equals: room } }, { deleted: { not_equals: true } }, ...(before ? [{ createdAt: { less_than: new Date(before).toISOString() } }] : []), ...(lines ? [lines] : [])] }
  const res = await payload.find({ collection: 'chat-messages', where: where as never, sort: '-createdAt', limit: PAGE + 1, depth: 0, overrideAccess: true })
  return { docs: res.docs.slice(0, PAGE).reverse(), more: res.docs.length > PAGE }
}

export async function snapshot(ctx: Ctx, connId: string) {
  const { payload, viewer, member, staff } = ctx
  const cursor = await currentSeq(payload)   // (taken first: changes during the snapshot come again with sync)
  // the lounge and every match room: each its own latest page (a busy lounge can't push a match room's history out)
  const matchIds = (await payload.find({ collection: 'matches', where: ON_BOARD, pagination: false, depth: 0, overrideAccess: true, select: {} })).docs.map((d) => String(d.id))
  const pages = await Promise.all(['lounge', ...matchIds].map((r) => latest(payload, r)))
  const roomDocs = pages.flatMap((pg) => pg.docs).sort((a, b) => Date.parse(a.createdAt) - Date.parse(b.createdAt))
  const roomImgs = await imagesFor(payload, roomDocs)
  const policy = await mediaPolicy(payload), myGroups = await joinedGroups(payload, viewer.kind === 'member' ? viewer.uid : null)
  const messages = roomDocs.map((d) => lockWire(toWire(d, roomImgs), viewer, policy, myGroups))
  let myDm: ReturnType<typeof toWire>[] = []
  if (member) {
    const dm = await payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: 'dm:' + member.id } }, { deleted: { not_equals: true } }] }, sort: '-createdAt', limit: PAGE, depth: 0, overrideAccess: true })
    const dmImgs = await imagesFor(payload, dm.docs)
    myDm = dm.docs.map((d) => toWire(d, dmImgs)).reverse()
  }
  const [muted, agent, threads, reports, mine] = await Promise.all([
    mutedMap(payload),
    agentInfo(payload),
    staff ? threadsFor(payload) : Promise.resolve(undefined),
    staff ? reportCounts(payload) : Promise.resolve(undefined),
    member ? myReports(payload, String(member.id)) : Promise.resolve([]),
  ])
  // member-to-member private chats: requests, accepted chats (+ their latest messages), people they blocked
  let pms: Awaited<ReturnType<typeof relationsOf>> = []
  const pmMsgs: Record<string, ReturnType<typeof toWire>[]> = {}
  if (member) {
    pms = await relationsOf(payload, String(member.id))
    const open = pms.filter((r) => r.status === 'accepted').slice(0, 40)
    await Promise.all(open.map(async (r) => {
      const res = await payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: pmRoom(String(member.id), r.uid) } }, { deleted: { not_equals: true } }] }, sort: '-createdAt', limit: PAGE, depth: 0, overrideAccess: true })
      const media = await imagesFor(payload, res.docs)
      pmMsgs[r.uid] = res.docs.map((d) => toWire(d, media)).reverse()
    }))
  }
  const receipts = await receiptsFor(ctx)
  const gcalls = member ? await liveGroupCalls(payload, String(member.id)) : []
  const { groups, gMsgs } = await groupsWithMessages(ctx, [])
  const ids = [...messages, ...myDm, ...Object.values(pmMsgs).flat(), ...Object.values(gMsgs).flat()].flatMap((m) => [m.by, m.reply?.by, m.sys?.uid])
  ids.push(...pms.map((r) => r.uid), ...gcalls.flatMap((c) => c.people.map((p) => p.uid)))
  if (threads) ids.push(...Object.keys(threads))
  const peers = peersFor(connId)   // (only those this viewer may see online)
  ids.push(...peers.map((p) => p.by))
  if (viewer.uid) ids.push(viewer.uid)
  const profiles = await profilesFor(payload, ids)
  const name = member?.displayName || (staff ? profiles[String(staff.id)]?.name : null) || null
  return {
    conn: connId,
    uid: viewer.uid,
    staff: viewer.kind === 'staff',
    canPost: viewer.kind === 'staff' || (!!member && member.status !== 'banned'),
    canEdit: viewer.kind === 'staff',
    me: viewer.uid ? (member ? meOf(member) : { name, email: staff?.email || null }) : null,
    // local-first sync: pull `sync` from here (src/chat/sync.ts)
    cursor,
    rulesAccepted: viewer.kind === 'staff' || !!member?.rulesAcceptedAt,
    messages,
    myDm,
    perms: ctx.perms,
    pms,
    pmMsgs,
    groups,
    gMsgs,
    threads,
    agent,
    muted,
    reports,
    myReports: mine,
    receipts,
    profiles,
    peers,
    ...(gcalls.length ? { gcalls } : {}),
  }
}

/* ---------- message rules (same checks as the browser; the server is the one that counts) ---------- */

/** `links`: web links are allowed there (an accepted private chat; a group's admins, or everyone in it); 'admins': only its admins may */
export function checkText(ctx: Ctx, cfg: ChatConfig, text: string, opts: { links?: boolean | 'admins' } = {}): string | null {
  const { t } = ctx
  const staff = ctx.viewer.kind === 'staff'
  if (text.length > cfg.maxLength) return t('chat.err.tooLong', { n: cfg.maxLength })
  if (unsafeIn(text)) return t('rule.unsafeLink')   // a known dangerous site: from nobody (src/chat/link-safety.ts)
  if (staff) return null // the partner team may share links, codes and contact details
  if (opts.links === 'admins' && hasLink(text)) return t('rule.linksAdmins')
  if (!opts.links && hasLink(text)) return t('rule.noLinks')
  if (opts.links === true) text = withoutLinks(text)   // (a link's own numbers aren't a phone number)
  if (/(promo\s*-?\s*code|promocode|bonus\s*code|ref(erral)?\s*(code|link)|invite\s*(code|link)|use\s*(my|this)\s*code|code\s*[:=])/i.test(text)) return t('rule.codes')   // (no exception: the chat is for everyone, the bookmakers' codes are on the website only)
  if (/[^\s@]+@[^\s@]+\.[^\s@]+/.test(text)) return t('rule.emails')
  if (/(\+?\d[\d\s().-]{7,}\d)/.test(text) && text.replace(/\D/g, '').length >= 8) return t('rule.phones')
  if (/(fixed\s*-?\s*match|sure\s*(odds|win|tips?)|guaranteed\s*(win|odds|profit)|vip\s*tips?|send\s*(me\s*)?money|mobile\s*money|inbox\s*me|dm\s*me|whatsapp\s*me|telegram\s*me)/i.test(text)) return t('rule.scams')
  if (hitsWord(text, cfg.banned)) return t('rule.language')   // the site-wide list (src/chat/words.ts)
  const letters = text.replace(/[^A-Za-z]/g, '')
  if (letters.length >= 12 && letters.replace(/[^A-Z]/g, '').length / letters.length > 0.7) return t('rule.caps')
  if (/(.)\1{9,}/.test(text)) return t('rule.spam')
  return null
}

/* ---------- guards ---------- */
export function needPoster(ctx: Ctx) {
  if (ctx.viewer.kind === 'staff') return
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  if (ctx.member.status === 'banned') throw new ChatError(ctx.t('chat.gate.readOnly'), 403)
  if (isMuted(ctx.member)) throw new ChatError(ctx.t('chat.mutedToast'), 403)
}
function needStaff(ctx: Ctx) {
  if (ctx.viewer.kind !== 'staff') throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
}
/** Can this viewer see that message? (direct chats: only the member and staff) */
function canSee(ctx: Ctx, room: string) {
  const pair = pmMembers(room)
  if (pair) return !!ctx.viewer.uid && pair.includes(ctx.viewer.uid) // private chats: only the two members
  if (room.startsWith('pm:')) return false
  if (!room.startsWith('dm:')) return true
  return ctx.viewer.kind === 'staff' || room.slice(3) === ctx.viewer.uid
}
/** a message this person can read; 404 for anything else */
export async function loadMessage(ctx: Ctx, id: unknown) {
  if (!isObjectId(id)) throw new ChatError(ctx.t('chat.quoteGone'), 404)
  const doc = await ctx.payload.findByID({ collection: 'chat-messages', id, depth: 0, overrideAccess: true, disableErrors: true })
  if (!doc || doc.deleted || (doc.expiresAt && Date.parse(doc.expiresAt) <= Date.now()) || !canSee(ctx, String(doc.room))) throw new ChatError(ctx.t('chat.quoteGone'), 404)
  const gid = groupIdOf(String(doc.room))
  if (gid && !(await roomAccess(ctx.payload, ctx.viewer, gid))?.canRead) throw new ChatError(ctx.t('chat.quoteGone'), 404)
  return doc
}

/* ---------- actions ---------- */
type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')

/** Checks shared by text and picture messages: who may post, where it goes, slow mode, the quoted message. */
export async function prepareSend(ctx: Ctx, b: Body, text: string, opts: { batch?: string; skipSlow?: boolean; sealed?: boolean; also?: string[] } = {}) {
  needPoster(ctx)
  const cfg = await chatConfig(ctx.payload)

  // where does it go? (and may links go there)
  let room: string, links: boolean | 'admins' = false
  const dmTo = b.dmTo ? str(b.dmTo, 40) : null
  const pmTo = b.pmTo ? str(b.pmTo, 40) : null
  if (pmTo) {
    // member → member: only inside an accepted private chat
    if (ctx.viewer.kind !== 'member' || !isObjectId(pmTo)) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
    const pair = await findPair(ctx.payload, ctx.viewer.uid as string, pmTo)
    if (!pair || pair.status !== 'accepted') throw new ChatError(ctx.t('pm.err.notAccepted'), 403)
    room = pmRoom(ctx.viewer.uid as string, pmTo)
    links = true
  } else if (b.room && groupIdOf(str(b.room, 40))) {
    const gid = groupIdOf(str(b.room, 40)) as string
    const acc = await roomAccess(ctx.payload, ctx.viewer, gid)
    if (!acc) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
    if (!acc.canPost) throw new ChatError(acc.room.kind === 'channel' && acc.status === 'member' ? ctx.t(acc.room.owner ? 'groups.err.channelOwned' : 'groups.err.channel') : acc.status === 'member' && postsBy(acc.room) === 'admins' ? ctx.t('groups.err.adminsOnly') : ctx.t(forKind(acc.room, 'groups.err.join')), 403)
    // the room's own blocked words (set by its owner / admins; the team isn't held to them, as with the site's list)
    if (ctx.viewer.kind !== 'staff' && [text, ...(opts.also ?? [])].some((x) => x && hitsWord(x, roomWords(acc.room)))) throw new ChatError(ctx.t(forKind(acc.room, 'rooms.err.blockedWord')))
    // an encrypted group takes only sealed messages (src/chat/e2ee.ts)
    if (acc.room.e2ee && !opts.sealed) throw new ChatError(ctx.t('e2ee.err.sealedOnly'), 400)
    room = groupRoom(gid)
    links = mayLink(acc) || 'admins'
  } else if (dmTo) {
    if (ctx.viewer.kind === 'member' && dmTo !== ctx.viewer.uid) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
    if (ctx.viewer.kind === 'staff') {
      if (!isObjectId(dmTo)) throw new ChatError(ctx.t('chat.err.notAllowed'), 400)
      const m = await ctx.payload.findByID({ collection: 'members', id: dmTo, depth: 0, overrideAccess: true, disableErrors: true })
      if (!m) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
    }
    room = 'dm:' + dmTo
  } else {
    room = str(b.room, 40) || 'lounge'
    if (room === 'lounge' && cfg.loungeTeamOnly && ctx.viewer.kind !== 'staff') throw new ChatError(ctx.t('chat.err.loungeTeam'), 403)
    if (room !== 'lounge') {
      if (!isObjectId(room)) throw new ChatError(ctx.t('chat.err.notAllowed'))
      const match = await ctx.payload.findByID({ collection: 'matches', id: room, depth: 0, overrideAccess: true, disableErrors: true })
      if (!match || !onBoard(match)) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
    }
  }

  // the words: a message, a poll's answers, a place's name
  for (const x of [text, ...(opts.also ?? [])]) { const problem = x && checkText(ctx, cfg, x, { links }); if (problem) throw new ChatError(problem) }

  // slow mode (members only)
  const uid = ctx.viewer.uid as string
  if (ctx.viewer.kind === 'member' && cfg.slowMs && !room.startsWith('dm:') && !room.startsWith('pm:')) {   // shared rooms only
    // several photos picked together (an album, like WhatsApp) count as one post: the 2nd…10th photo of the same batch, in
    // the same room, within 3 minutes of the first, skip the wait
    const bt = opts.batch ? await albumOf(uid) : undefined
    const inBatch = !!bt && bt.id === opts.batch && bt.room === room && bt.n < ALBUM_MAX && Date.now() - bt.at < 180_000
    const wait = (await lastPostAt(uid)) + cfg.slowMs - Date.now()
    if (wait > 0 && !inBatch && !opts.skipSlow) throw new ChatError(ctx.t('rule.slow', { s: Math.ceil(wait / 1000) }), 429)
  }

  // reply: always quote the stored message, never what the browser claims
  let reply: { msgId: string; author?: string; by: string | null; text: string; kind?: 'photo' | 'voice' | 'video' | 'doc'; thumb?: string; dur?: number } | undefined
  const r = (typeof b.reply === 'string' ? JSON.parse(b.reply || 'null') : b.reply) as Body | null
  if (r && r.id) {
    const q = await loadMessage(ctx, r.id)
    const w = toWire(q)
    reply = { msgId: w.id, by: w.by, text: isSealed(q) ? '' : (w.text || '').slice(0, 140), ...(q.author ? { author: String(q.author) } : {}) }   // (a sealed message: the quote is inside the new one)
    // replying to a picture / voice message: remember what it was, so the quote can show a thumbnail or the length
    const imgId = q.image && typeof q.image === 'object' ? String((q.image as { id: string }).id) : q.image ? String(q.image) : null
    const voiceId = q.voice && typeof q.voice === 'object' ? String((q.voice as { id: string }).id) : q.voice ? String(q.voice) : null
    if (imgId) { const im = await ctx.payload.findByID({ collection: 'chat-images', id: imgId, depth: 0, overrideAccess: true, disableErrors: true }); reply.kind = 'photo'; if (im?.thumb) reply.thumb = im.thumb }
    else if (voiceId) { const v = await ctx.payload.findByID({ collection: 'chat-voice', id: voiceId, depth: 0, overrideAccess: true, disableErrors: true }); reply.kind = 'voice'; if (v?.duration) reply.dur = Number(v.duration) }
    else if (q.attachment) {
      const aid = typeof q.attachment === 'object' ? String((q.attachment as { id: string }).id) : String(q.attachment)
      const a = await ctx.payload.findByID({ collection: 'chat-attachments', id: aid, depth: 0, overrideAccess: true, disableErrors: true })
      if (a) { reply.kind = a.kind === 'video' ? 'video' : 'doc'; if (a.thumb) reply.thumb = a.thumb; if (a.duration) reply.dur = Number(a.duration); if (a.kind === 'doc' && !reply.text && a.name) reply.text = String(a.name).slice(0, 140) }
    }
  }
  return { room, reply, uid }
}

/** When the author wrote it, as their phone says (ms). A date that can't be right (ahead of us, over 30 days old) is left out. */
function writtenAt(v: unknown): string | undefined {
  const at = Number(v), now = Date.now()
  return v != null && v !== '' && Number.isFinite(at) && at <= now + 5 * 60e3 && at > now - 30 * 86400e3 ? new Date(at).toISOString() : undefined
}

export async function createMessage(ctx: Ctx, b: Body, p: Awaited<ReturnType<typeof prepareSend>>, text: string, image?: string, voice?: string, extra: { forwarded?: boolean; sticker?: string; cipher?: Cipher; file?: string; story?: Record<string, unknown>; call?: Record<string, unknown>; attachment?: string; kind?: 'video' | 'doc'; preview?: Record<string, unknown>; once?: boolean; poll?: { multi: boolean; n?: number }; options?: string[]; card?: Card } = {}) {
  await notePost(p.uid)
  const timer = await timerOf(ctx.payload, p.room)   // disappearing messages (src/chat/timers.ts)
  const doc = await ctx.payload.create({
    collection: 'chat-messages',
    overrideAccess: true,
    data: {
      room: p.room,
      text,
      image,
      voice,
      isMod: ctx.viewer.kind === 'staff',
      ...(extra.forwarded ? { forwarded: true } : {}),
      ...(extra.sticker ? { sticker: extra.sticker } : {}),
      ...(extra.cipher ? { cipher: extra.cipher } : {}),
      ...(extra.file ? { file: extra.file } : {}),
      ...(extra.story ? { story: extra.story } : {}),
      ...(extra.call ? { call: extra.call } : {}),
      ...(extra.attachment ? { attachment: extra.attachment } : {}),
      ...(extra.preview ? { preview: extra.preview } : {}),
      ...(timer ? { expiresAt: new Date(Date.now() + timer * 1000).toISOString() } : {}),
      ...(extra.once ? { once: true, onceBy: [], onceUntil: new Date(Date.now() + ONCE_DAYS * 86400e3).toISOString() } : {}),
      ...(extra.poll ? { poll: extra.poll } : {}),
      ...(extra.options ? { pollOptions: JSON.stringify(extra.options) } : {}),
      ...(extra.card ? { card: JSON.stringify(extra.card) } : {}),
      clientId: str(b.clientId, 40) || undefined,
      sentAt: writtenAt(b.sentAt),
      ...(ctx.viewer.kind === 'staff' ? { staffAuthor: p.uid } : { author: p.uid }),
      ...(p.reply ? { reply: p.reply } : {}),
    },
  })
  if (ctx.viewer.kind === 'staff') touchStaff(ctx).catch(() => {})
  // notifications for whoever should hear about it and isn't looking (runs in the background)
  pushForMessage(ctx.payload, {
    id: String(doc.id), room: p.room, text: extra.card?.gif ? '' : extra.card?.loc ? extra.card.loc.name || '' : text, kind: extra.cipher ? 'e2ee' : extra.call ? 'call' : image ? 'photo' : voice ? 'voice' : extra.kind ? extra.kind : extra.sticker ? 'sticker' : extra.poll ? 'poll' : extra.card ? (extra.card.loc ? 'location' : extra.card.gif ? 'gif' : 'contact') : 'text', replyTo: p.reply?.by || null,
    authorKind: ctx.viewer.kind === 'staff' ? 'staff' : 'member', authorUid: p.uid,
    authorName: (ctx.member?.displayName || ctx.staff?.name || ctx.t('push.team')).slice(0, 40),
    expiresAt: doc.expiresAt ? Date.parse(String(doc.expiresAt)) : null,
  })
  return { id: String(doc.id) }
}

export async function send(ctx: Ctx, b: Body) {
  if (b.cipher !== undefined) return sendSealed(ctx, b)   // end-to-end encrypted (src/chat/e2ee.ts)
  if (b.poll) return sendPoll(ctx, b)   // (src/chat/polls.ts)
  if (b.loc || b.contact || b.gif) return sendCard(ctx, b)   // a place, a person, a GIF (src/chat/cards.ts)
  const text = str(b.text, 5000).trim()
  if (!text) throw new ChatError(ctx.t('chat.sendFailed'))
  const p = await prepareSend(ctx, b, text)
  const preview = b.preview ? await previewForSend(ctx, text, b.preview) : undefined   // (src/chat/preview.ts)
  return createMessage(ctx, b, p, text, undefined, undefined, preview ? { preview } : {})
}

/**
 * A picture (+ optional caption), multipart: file, room | dmTo, text, clientId, reply (JSON).
 * Members: only in their own direct chat with the team. Staff: everywhere.
 */
const ALBUM_MAX = 10   // photos picked and sent together
export async function sendImage(ctx: Ctx, form: FormData) {
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  const text = str(b.text, 5000).trim()
  const batch = /^[\w-]{4,40}$/.test(String(b.batch || '')) ? String(b.batch) : undefined
  const p = await prepareSend(ctx, b, text, { batch })
  // members: their chat with the team always; private chats when Chat settings → Private chats → Pictures is on; shared rooms with the role right
  await needPictures(ctx, p.room)
  const file = form.get('file')
  let data: Buffer, thumb = ''
  try {
    if (!(file instanceof File)) throw new AvatarError('missing')
    ;({ data, thumb } = await prepareChatImage(file)) // Payload reads width / height from the file
  } catch (e) {
    if (e instanceof AvatarError) throw new ChatError(ctx.t(e.message === 'tooBig' ? 'chat.err.imageTooBig' : 'auth.err.photoType'))
    throw e
  }
  const img = await ctx.payload.create({
    collection: 'chat-images',
    overrideAccess: true,
    data: { room: p.room, thumb },
    file: { data, mimetype: 'image/webp', name: `chat-${randomBytes(12).toString('hex')}.webp`, size: data.length },
  })
  if (batch && ctx.viewer.uid) await noteAlbumPhoto(ctx.viewer.uid, batch, p.room)
  return createMessage(ctx, b, p, text, String(img.id))
}

const VOICE_TYPES: Record<string, string> = { 'audio/webm': 'webm', 'audio/ogg': 'ogg', 'audio/mp4': 'm4a', 'audio/x-m4a': 'm4a', 'audio/aac': 'aac', 'audio/mpeg': 'mp3' }
export const VOICE_MAX_BYTES = 4 * 1024 * 1024
/**
 * A voice message (multipart: file + duration + peaks, plus the usual room / dmTo / pmTo / reply / clientId).
 * Allowed: the team; a member in their chat with the team or in a private chat; in shared rooms members need the role right
 * "Send pictures & voice messages" — the same rule as pictures.
 */
export async function sendVoice(ctx: Ctx, form: FormData) {
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  const p = await prepareSend(ctx, b, '')
  const shared = !p.room.startsWith('dm:') && !p.room.startsWith('pm:')
  if (ctx.viewer.kind !== 'staff' && shared && !ctx.perms.sendPictures) throw new ChatError(ctx.t('chat.err.voiceNotHere'), 403)
  if (ctx.viewer.kind !== 'staff' && p.room.startsWith('pm:') && !(await chatConfig(ctx.payload)).pmVoice) throw new ChatError(ctx.t('chat.err.pmVoiceOff'), 403)   // Chat settings → Private chats
  if (roomMedia(await mediaPolicy(ctx.payload), p.room)?.view === 'none') throw new ChatError(ctx.t('chat.err.mediaOff'), 403)   // text-only room
  const file = form.get('file')
  const type = file instanceof File ? String(file.type || '').split(';')[0].trim().toLowerCase() : ''
  if (!(file instanceof File) || !file.size || !VOICE_TYPES[type]) throw new ChatError(ctx.t('chat.err.voiceType'))
  if (file.size > VOICE_MAX_BYTES) throw new ChatError(ctx.t('chat.err.voiceTooLong'))
  const cfg = await ctx.payload.findGlobal({ slug: 'chat-settings', depth: 0 })
  const max = Number(cfg.voiceMaxSeconds) || 120
  const dur = Math.max(0, Math.min(600, Number(b.duration) || 0))
  if (dur < 0.5) throw new ChatError(ctx.t('chat.err.voiceShort'))
  if (dur > max + 3) throw new ChatError(ctx.t('chat.err.voiceTooLong'))
  let peaks: number[] = []
  try { const a = JSON.parse(String(b.peaks || '[]')); if (Array.isArray(a)) peaks = a.slice(0, 64).map((x) => Math.max(0, Math.min(100, Math.round(Number(x) || 0)))) } catch { /* no waveform */ }
  const data = Buffer.from(await file.arrayBuffer())
  const voice = await ctx.payload.create({
    collection: 'chat-voice', overrideAccess: true,
    data: { room: p.room, duration: Math.round(dur * 10) / 10, peaks },
    file: { data, mimetype: type, name: `voice-${randomBytes(12).toString('hex')}.${VOICE_TYPES[type]}`, size: data.length },
  })
  return createMessage(ctx, b, p, '', undefined, String(voice.id))
}

export async function react(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const key = reactionKey(b.key)
  if (!key) throw new ChatError(ctx.t('chat.reactionFailed'))
  const doc = await loadMessage(ctx, b.id)
  const uid = ctx.viewer.uid as string
  const rx = (doc.reactions && typeof doc.reactions === 'object' ? { ...(doc.reactions as Record<string, Record<string, boolean>>) } : {}) as Record<string, Record<string, boolean>>
  // one reaction per person per message (like WhatsApp): a new one replaces the previous one
  if (b.on) for (const k of Object.keys(rx)) if (k !== key && rx[k] && rx[k][uid]) { const o = { ...rx[k] }; delete o[uid]; rx[k] = o }
  const set = { ...(rx[key] || {}) }
  if (b.on) set[uid] = true
  else delete set[uid]
  rx[key] = set
  for (const k of Object.keys(rx)) if (!rx[k] || !Object.keys(rx[k]).length) delete rx[k]   // (nobody's any more)
  // the latest reaction (who, which, when) — the chat list shows it like WhatsApp; taking it back clears it
  const prev = doc.lastReact as { by?: string } | null | undefined
  const lastReact = b.on ? { by: uid, k: key, at: Date.now() } : prev && prev.by === uid ? null : prev || null
  await ctx.payload.update({ collection: 'chat-messages', id: doc.id, data: { reactions: rx, lastReact }, overrideAccess: true })
  return {}
}

/** How long after sending a message can still be changed. */
export const EDIT_WINDOW_MS = 3600_000

/** Change the text of my own message (members: theirs, the team: theirs), within an hour; the same rules as sending.
 *  Everyone sees the new text through the message hook (a `msg` event with `edited`). */
export async function edit(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const doc = await loadMessage(ctx, b.id)
  const mine = ctx.viewer.kind === 'staff' ? String(doc.staffAuthor || '') === ctx.viewer.uid : String(doc.author || '') === ctx.viewer.uid
  if (!mine || doc.forwarded || doc.event || doc.once || doc.note || doc.poll || doc.card) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  if (Date.now() - Date.parse(doc.createdAt) > EDIT_WINDOW_MS) throw new ChatError(ctx.t('chat.err.editTooLate'), 403)
  if (isSealed(doc)) {
    // a sealed message is changed by sealing the new text: the server can't check it
    const cipher = cipherOf(ctx, b.cipher)
    Object.assign(cipher, await sealedBy(ctx, doc.room as string, cipher))   // (it may be another device of mine than the one that sent it)
    const at = new Date().toISOString()
    await keepVersion(ctx, doc, { cipher: doc.cipher })
    await ctx.payload.update({ collection: 'chat-messages', id: doc.id, overrideAccess: true, data: { cipher, editedAt: at } })
    return { edited: Date.parse(at) }
  }
  const text = str(b.text, 5000).trim()
  if (!text && !doc.image && !doc.attachment) throw new ChatError(ctx.t('chat.sendFailed'))
  if (text === String(doc.text || '')) return { edited: doc.editedAt ? Date.parse(doc.editedAt) : null }
  const cfg = await chatConfig(ctx.payload)
  if (text) {
    const gid = groupIdOf(String(doc.room)), acc = gid && ctx.viewer.kind !== 'staff' ? await roomAccess(ctx.payload, ctx.viewer, gid) : null
    if (gid && ctx.viewer.kind !== 'staff' && !acc?.canPost) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
    const problem = checkText(ctx, cfg, text, { links: acc ? mayLink(acc) || 'admins' : String(doc.room).startsWith('pm:') })
    if (problem) throw new ChatError(problem)
    if (acc && hitsWord(text, roomWords(acc.room))) throw new ChatError(ctx.t(forKind(acc.room, 'rooms.err.blockedWord')))
  }
  const editedAt = new Date().toISOString()
  await keepVersion(ctx, doc, { text: String(doc.text || '') })
  // its link preview goes when the link is no longer in the text
  const prev = doc.preview as { url?: string } | null | undefined
  const dropPreview = !!prev?.url && !holdsLink(text, prev.url)
  await ctx.payload.update({ collection: 'chat-messages', id: doc.id, overrideAccess: true, data: { text, editedAt, ...(dropPreview ? { preview: null } : {}) } })
  return { edited: Date.parse(editedAt) }
}

const EDITS_KEPT = 20   // versions kept per message (older ones go)
/** The version before an edit, kept so the people in the chat can see what changed (`message-edits`). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
async function keepVersion(ctx: Ctx, doc: any, was: { text?: string; cipher?: unknown }) {
  await ctx.payload.create({
    collection: 'chat-message-edits', overrideAccess: true,
    data: { message: String(doc.id), room: String(doc.room), by: ctx.viewer.uid || undefined, at: doc.editedAt || doc.createdAt, ...(was.cipher ? { cipher: was.cipher as never } : { text: was.text || '' }) },
  })
  const all = await ctx.payload.find({ collection: 'chat-message-edits', where: { message: { equals: String(doc.id) } }, sort: '-at', limit: 100, depth: 0, overrideAccess: true, select: { at: true } })
  for (const old of all.docs.slice(EDITS_KEPT)) await ctx.payload.delete({ collection: 'chat-message-edits', id: old.id, overrideAccess: true }).catch(() => {})
}

/** The earlier versions of a message, newest first: { versions: [{ text | cipher, at }] }, for whoever can read it. */
export async function messageEdits(ctx: Ctx, b: Body) {
  const doc = await loadMessage(ctx, b.id)
  if (!doc.editedAt) return { versions: [] }
  const res = await ctx.payload.find({ collection: 'chat-message-edits', where: { message: { equals: String(doc.id) } }, sort: '-at', limit: EDITS_KEPT, depth: 0, overrideAccess: true })
  return { versions: res.docs.map((v) => ({ at: Date.parse(String(v.at)) || 0, ...(v.cipher && typeof v.cipher === 'object' ? { cipher: v.cipher } : { text: String(v.text || '') }) })) }
}

/** Why a message is reported (the app's choices); anything else counts as "other". */
const REPORT_WHY = ['selling', 'abuse', 'spam', 'scam', 'promo', 'other'] as const
export async function report(ctx: Ctx, b: Body) {
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const reason = REPORT_WHY.find((r) => r === b.reason) || 'other'
  const note = str(b.note, 140).trim()
  const doc = await loadMessage(ctx, b.id)
  const dup = await ctx.payload.count({ collection: 'chat-reports', where: { and: [{ message: { equals: doc.id } }, { reporter: { equals: ctx.member.id } }] }, overrideAccess: true })
  if (dup.totalDocs) return {}
  await ctx.payload.create({
    collection: 'chat-reports',
    overrideAccess: true,
    // a sealed message: the server can't read it, so the reporter's phone sends the text as it shows it (marked as such)
    data: { message: doc.id, messageText: isSealed(doc) ? str(b.plain, 500) : String(doc.text).slice(0, 500), fromReporter: isSealed(doc), messageAuthor: doc.author || undefined, room: String(doc.room), reporter: ctx.member.id, reason, ...(note ? { note } : {}), status: 'open' },
  })
  return {}
}

export async function remove(ctx: Ctx, b: Body) {
  const doc = await loadMessage(ctx, b.id)
  const own = ctx.viewer.kind === 'member' && String(doc.author || '') === ctx.viewer.uid
  if (!own) needStaff(ctx)
  await ctx.payload.update({
    collection: 'chat-messages',
    id: doc.id,
    overrideAccess: true,
    data: { deleted: true, deletedBy: ctx.staff ? ctx.staff.email : 'author', deletedAt: new Date().toISOString() },
  })
  await ctx.payload.delete({ collection: 'chat-message-edits', where: { message: { equals: String(doc.id) } }, overrideAccess: true }).catch(() => {})   // (its earlier versions go with it)
  await dropTranslations(ctx.payload, String(doc.id)).catch(() => {})
  return {}
}

export async function mute(ctx: Ctx, b: Body) {
  needStaff(ctx)
  const id = str(b.uid, 40)
  if (!isObjectId(id)) throw new ChatError(ctx.t('chat.muteFailed'))
  await ctx.payload.update({ collection: 'members', id, overrideAccess: true, data: b.on ? { status: 'muted', mutedUntil: null } : { status: 'active', mutedUntil: null } })
  return {}
}

export async function acceptRules(ctx: Ctx) {
  if (!ctx.member) return {}
  if (!ctx.member.rulesAcceptedAt) await ctx.payload.update({ collection: 'members', id: ctx.member.id, overrideAccess: true, data: { rulesAcceptedAt: new Date().toISOString() } })
  return {}
}

export async function presence(ctx: Ctx, b: Body) {
  const room = b.room == null ? null : str(b.room, 40)
  setPresence(str(b.conn, 60), ctx.viewer.uid, { room: room && ROOM_RE.test(room) ? room : null, typing: !!b.typing })
  return {}
}

async function touchStaff(ctx: Ctx) {
  if (!ctx.staff) return
  await ctx.payload.update({ collection: 'users', id: ctx.staff.id, overrideAccess: true, data: { chatLastSeenAt: new Date().toISOString() } })
  broadcast({ type: 'agent', agent: await agentInfo(ctx.payload) })
}

export async function seen(ctx: Ctx) {
  if (ctx.member) await ctx.payload.update({ collection: 'members', id: ctx.member.id, overrideAccess: true, data: { lastSeenAt: new Date().toISOString() } })
  else await touchStaff(ctx)
  return {}
}

/** Staff: the messages of one member's direct chat. */
export async function thread(ctx: Ctx, b: Body) {
  needStaff(ctx)
  const uid = str(b.uid, 40)
  if (!isObjectId(uid)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const res = await ctx.payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: 'dm:' + uid } }, { deleted: { not_equals: true } }] }, sort: '-createdAt', limit: PAGE, depth: 0, overrideAccess: true })
  const imgs = await imagesFor(ctx.payload, res.docs)
  const list = res.docs.map((d) => toWire(d, imgs)).reverse()
  return { list, profiles: await profilesFor(ctx.payload, [uid, ...list.map((m) => m.by)]) }
}

/** The app's conversation id → the stored room, for someone who may read it (else refused). `lock`: a room whose media
 *  rule applies. */
async function readableRoom(ctx: Ctx, room: string) {
  const uid = ctx.viewer.uid
  let stored: string | null = null, lock = false, lines: Where | null = null
  const gid = groupIdOf(room)
  if (room === 'support') { if (ctx.viewer.kind === 'member' && uid) stored = 'dm:' + uid }
  else if (room.startsWith('sup:')) { if (ctx.viewer.kind === 'staff' && isObjectId(room.slice(4))) stored = 'dm:' + room.slice(4) }
  else if (room.startsWith('pm:')) {
    const other = room.slice(3)
    if (ctx.viewer.kind === 'member' && uid && isObjectId(other)) { const pair = await findPair(ctx.payload, uid, other); if (pair && pair.status === 'accepted') stored = pmRoom(uid, other) }
  }
  else if (gid) { const acc = await roomAccess(ctx.payload, ctx.viewer, gid); if (acc && acc.canRead) { stored = room; lock = true; lines = linesWhere(ctx.viewer, { member: acc.status === 'member', admin: acc.isAdmin }, acc.room.memberContact === true) } }
  else if (room === 'lounge' || /^[a-f0-9]{24}$/i.test(room)) { stored = room; lock = true }   // the lounge, a match room
  if (!stored) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  return { stored, lock, lines }
}

/** Messages as this viewer may see them (media rules), with the people in them. */
async function wireList(ctx: Ctx, docs: Awaited<ReturnType<typeof latest>>['docs'], lock: boolean) {
  const imgs = await imagesFor(ctx.payload, docs)
  let list = docs.map((d) => toWire(d, imgs))
  if (lock) { const policy = await mediaPolicy(ctx.payload), mine = await joinedGroups(ctx.payload, ctx.viewer.kind === 'member' ? ctx.viewer.uid || null : null); list = list.map((w) => lockWire(w, ctx.viewer, policy, mine)) }
  return { list, profiles: await profilesFor(ctx.payload, list.flatMap((m) => [m.by, m.reply?.by, m.sys?.uid])) }
}

/**
 * Older messages of one conversation (scrolling up): the PAGE messages before `before` (ms), newest last, + whether there
 * are more. Same rights as reading it live: a group only if the viewer may read it, a private chat only between its two
 * members, the help chat only for its member / the team; media locked per the room's rule like everywhere else.
 */
export async function history(ctx: Ctx, b: Body) {
  const before = Math.floor(Number(b.before) || 0)
  if (!before) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const { stored, lock, lines } = await readableRoom(ctx, str(b.room, 60))
  const { docs, more } = await latest(ctx.payload, stored, before, lines)
  return { more, ...(await wireList(ctx, docs, lock)) }
}

/* ---------- pinned messages (at the top of a chat, for everyone in it) ---------- */
export const MAX_PINNED = 3
const pinnedIn = (ctx: Ctx, stored: string) => ctx.payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: stored } }, { pinnedAt: { exists: true } }, { pinnedAt: { not_equals: null } }, { deleted: { not_equals: true } }] }, sort: '-pinnedAt', limit: 20, depth: 0, overrideAccess: true })

/** Who may pin there: both people of an accepted private chat, a member in their help chat, a group's admins, the team
 *  everywhere it can read. */
async function mayPin(ctx: Ctx, stored: string) {
  if (ctx.viewer.kind === 'staff') return true
  const pair = pmMembers(stored), gid = groupIdOf(stored)
  if (pair) return (await findPair(ctx.payload, pair[0], pair[1]))?.status === 'accepted'
  if (gid) { const acc = await roomAccess(ctx.payload, ctx.viewer, gid); return !!acc?.isAdmin }
  return stored === 'dm:' + ctx.viewer.uid
}

/** Pin a message or take it down. At most MAX_PINNED: a new one takes the place of the oldest. Everyone gets the
 *  message again (`msg` event, `sync`) with `pin`. */
export async function pinMessage(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const doc = await loadMessage(ctx, b.id), stored = String(doc.room)
  if (doc.event || doc.call || doc.once || doc.note || !(await mayPin(ctx, stored))) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const set = (id: string | number, at: string | null) => ctx.payload.update({ collection: 'chat-messages', id, overrideAccess: true, data: { pinnedAt: at } })
  if (!b.on) {
    if (doc.pinnedAt) await set(doc.id, null)
    return { pin: null }
  }
  if (doc.pinnedAt) return { pin: Date.parse(doc.pinnedAt) }
  const at = new Date().toISOString()
  await set(doc.id, at)
  for (const old of (await pinnedIn(ctx, stored)).docs.slice(MAX_PINNED)) await set(old.id, null)
  return { pin: Date.parse(at) }
}

/** The pinned messages of a chat, newest pin first (they may be older than what the phone holds). */
export async function pins(ctx: Ctx, b: Body) {
  const { stored, lock } = await readableRoom(ctx, str(b.room, 60))
  return wireList(ctx, (await pinnedIn(ctx, stored)).docs, lock)
}

export async function profiles(ctx: Ctx, b: Body) {
  const ids = Array.isArray(b.ids) ? b.ids.slice(0, 200) : []
  return { profiles: await profilesFor(ctx.payload, ids as string[]) }
}

/* ---------- accounts (members) ---------- */
const COLORS = ['#E5484D', '#F76B15', '#FFB224', '#46A758', '#12A594', '#0090FF', '#3E63DD', '#8E4EC6', '#D6409F', '#AD7F58']
export const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/

const NAME_RE = /^[\p{L}\p{N}][\p{L}\p{N} _.'-]{0,22}[\p{L}\p{N}]$/u

/** Username rules: 2–24 letters/numbers (spaces, _ . ' - inside), allowed words, not used by another member or by the team. */
export async function checkName(ctx: Ctx, raw: unknown, exceptMember?: string) {
  const name = str(raw, 100).trim().replace(/\s+/g, ' ')
  if (!NAME_RE.test(name)) throw new ChatError(ctx.t('auth.err.username'))
  const cfg = await chatConfig(ctx.payload)
  if (checkText({ ...ctx, viewer: { kind: 'member', uid: null } }, cfg, name)) throw new ChatError(ctx.t('auth.err.nameNotAllowed'))
  const key = name.toLowerCase()
  const taken = await ctx.payload.find({ collection: 'members', where: { nameKey: { equals: key } }, limit: 1, depth: 0, overrideAccess: true, select: {} })
  if (taken.docs.length && String(taken.docs[0].id) !== exceptMember) throw new ChatError(ctx.t('auth.err.nameTaken'), 409)
  // nobody may look like the partner team
  const staff = await ctx.payload.find({ collection: 'users', pagination: false, depth: 0, overrideAccess: true, select: { name: true } })
  const reserved = [cfg.agentName, ...staff.docs.map((u) => u.name)].filter(Boolean).map((n) => String(n).trim().toLowerCase())
  if (reserved.includes(key)) throw new ChatError(ctx.t('auth.err.nameTaken'), 409)
  return name
}

export async function signUp(ctx: Ctx, b: Body) {
  const email = str(b.email, 200).trim().toLowerCase()
  const password = str(b.password, 200)
  const displayName = await checkName(ctx, b.name)
  if (!EMAIL_RE.test(email)) throw new ChatError(ctx.t('auth.err.email'))
  if (password.length < 8) throw new ChatError(ctx.t('auth.err.password'))
  const taken = await ctx.payload.count({ collection: 'members', where: { email: { equals: email } }, overrideAccess: true })
  if (taken.totalDocs) throw new ChatError(ctx.t('auth.err.emailTaken'), 409)
  await ctx.payload.create({
    collection: 'members',
    overrideAccess: false, // public sign-up: field access keeps role / status at their defaults
    // no gradient picked → a random one, straight away
    data: { displayName, email, password, avatarGradient: isGradient(b.gradient) ? b.gradient : randomGradient() },
  })
  const created = await ctx.payload.find({ collection: 'members', where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true })
  if (created.docs[0]) await autoJoin(ctx.payload, String(created.docs[0].id))
  return logIn(ctx, { email, password })
}

/** A @username as typed → the stored form; refused when malformed or someone else has it. */
export async function checkUsername(ctx: Ctx, raw: unknown, me?: string): Promise<string> {
  const name = cleanUsername(raw)
  if (!name) throw new ChatError(ctx.t('auth.err.handle'))
  if (await usernameTaken(ctx.payload, name, me)) throw new ChatError(ctx.t('auth.err.usernameTaken'))
  return name
}

/** "About": one short line (140), the site's banned words refused like in a message */
export async function checkAbout(ctx: Ctx, raw: unknown): Promise<string> {
  const about = str(raw, 140).replace(/\s+/g, ' ').trim()
  if (about) {
    const problem = checkText(ctx, await chatConfig(ctx.payload), about)
    if (problem) throw new ChatError(problem)
  }
  return about
}

/** A member edits their own name / @username / about / gradient (the photo goes through uploadAvatar). */
export async function updateProfile(ctx: Ctx, b: Body) {
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const data: Partial<Member> = {}
  if (b.name !== undefined) data.displayName = await checkName(ctx, b.name, String(ctx.member.id))
  if (b.username !== undefined) data.username = await checkUsername(ctx, b.username, String(ctx.member.id))
  if (b.about !== undefined) data.about = await checkAbout(ctx, b.about)
  if (b.gradient !== undefined) {
    if (!isGradient(b.gradient)) throw new ChatError(ctx.t('auth.err.generic'))
    data.avatarGradient = b.gradient
  }
  if (b.removePhoto && ctx.member.avatar) {
    data.avatar = null
    await ctx.payload.update({ collection: 'members', id: ctx.member.id, data, overrideAccess: true })
    await dropMedia(ctx.payload, ctx.member.avatar)
    return {}
  }
  if (Object.keys(data).length) await ctx.payload.update({ collection: 'members', id: ctx.member.id, data, overrideAccess: true })
  return {}
}

/** Profile photo upload (multipart, field "file"). */
export async function uploadAvatar(ctx: Ctx, file: File | null) {
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  let id
  try {
    id = await storeAvatar(ctx.payload, file as File, String(ctx.member.id))
  } catch (e) {
    if (e instanceof AvatarError) throw new ChatError(ctx.t(e.message === 'tooBig' ? 'auth.err.photoTooBig' : 'auth.err.photoType'))
    throw e
  }
  const old = ctx.member.avatar
  await ctx.payload.update({ collection: 'members', id: ctx.member.id, data: { avatar: id }, overrideAccess: true })
  if (old) await dropMedia(ctx.payload, old)
  const p = await profilesFor(ctx.payload, [String(ctx.member.id)])
  return { avatarUrl: p[String(ctx.member.id)]?.avatarUrl || null }
}

export async function logIn(ctx: Ctx, b: Body) {
  const email = str(b.email, 200).trim().toLowerCase()
  const password = str(b.password, 200)
  if (!email || !password) throw new ChatError(ctx.t('auth.err.invalid'), 401)
  await passwordSignInAllowed(ctx, email)   // one device: a device signed in (or a two-step password) means sign-in by code
  try {
    const res = await ctx.payload.login({ collection: 'members', data: { email, password } })
    if (!res.token) throw new Error('no token')
    return { token: res.token, exp: res.exp ?? null, name: (res.user as Member).displayName }
  } catch (e) {
    const name = e instanceof Error ? e.name : ''
    if (name === 'LockedAuth') throw new ChatError(ctx.t('auth.err.locked'), 429)
    throw new ChatError(ctx.t('auth.err.invalid'), 401)
  }
}


/**
 * The app renews its sign-in token before it runs out (30 days): same session, new token and expiry. The website doesn't
 * need it (its cookie is renewed by signing in again).
 */
export async function refreshToken(ctx: Ctx) {
  if (!ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const req = await createLocalReq({ user: { ...ctx.member, collection: 'members' } as never }, ctx.payload)
  const r = await refreshOperation({ collection: ctx.payload.collections.members, req })
  await touchDevice(ctx)
  return { token: r.refreshedToken, exp: r.exp, name: ctx.member.displayName }
}

/** Signing out ends this sign-in on the server too (the session), so a token copied from the phone stops working. */
export async function endSession(ctx: Ctx) {
  if (!ctx.member) return
  await deviceSignedOut(ctx).catch(() => {})
  const req = await createLocalReq({ user: { ...ctx.member, collection: 'members' } as never }, ctx.payload)
  try { await logoutOperation({ collection: ctx.payload.collections.members, req }) } catch {}
}

/** J5 Delete my account, for good. `confirm` must be "DELETE" (the app makes the member type it). My messages stay,
 *  shown as "Deleted account"; what else goes or passes on: src/chat/forget.ts (the members' delete hook). */
export async function deleteAccount(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  if (b.confirm !== 'DELETE') throw new ChatError(ctx.t('chat.err.confirmDelete'))
  await endSession(ctx)
  await ctx.payload.delete({ collection: 'members', id: ctx.member.id, overrideAccess: true })
  return {}
}

/* ---------- forgot password (approved by the team in the back office, no email needed) ---------- */
const RESET_TTL = 7 * 86400e3 // a request can wait 7 days for the team
const APPROVED_TTL = 2 * 86400e3 // after approval the member has 48 h to pick a new password
const sha = (t: string) => createHash('sha256').update(t).digest('hex')

export async function forgot(ctx: Ctx, b: Body) {
  const email = str(b.email, 200).trim().toLowerCase()
  if (!EMAIL_RE.test(email)) throw new ChatError(ctx.t('auth.err.email'))
  const p = ctx.payload
  const today = await p.count({ collection: 'password-resets', where: { and: [{ kind: { not_equals: 'staff' } }, { email: { equals: email } }, { createdAt: { greater_than: new Date(Date.now() - 86400e3).toISOString() } }] }, overrideAccess: true })
  if (today.totalDocs >= 3) throw new ChatError(ctx.t('auth.err.tooManyRequests'), 429)
  const member = await p.find({ collection: 'members', where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true })
  // an older open request for the same email is replaced by this one
  await p.update({ collection: 'password-resets', where: { and: [{ kind: { not_equals: 'staff' } }, { email: { equals: email } }, { status: { in: ['pending', 'approved'] } }] }, data: { status: 'expired' }, overrideAccess: true })
  const token = randomBytes(32).toString('base64url')
  // same answer whether or not the email has an account (no account lookups from the outside); the team sees the difference
  const doc = await p.create({
    collection: 'password-resets',
    overrideAccess: true,
    data: { kind: 'member', email, member: member.docs[0]?.id, note: str(b.note, 500).trim() || undefined, status: 'pending', tokenHash: sha(token), expiresAt: new Date(Date.now() + RESET_TTL).toISOString() },
  })
  return { id: String(doc.id), token }
}

async function loadReset(ctx: Ctx, b: Body) {
  const id = str(b.id, 40), token = str(b.token, 100)
  if (!isObjectId(id) || !token) throw new ChatError(ctx.t('auth.err.resetInvalid'), 404)
  const doc = await ctx.payload.findByID({ collection: 'password-resets', id, depth: 0, overrideAccess: true, showHiddenFields: true, disableErrors: true })
  const a = Buffer.from(sha(token)), h = Buffer.from(String(doc?.tokenHash || ''))
  if (!doc || doc.kind === 'staff' || a.length !== h.length || !timingSafeEqual(a, h)) throw new ChatError(ctx.t('auth.err.resetInvalid'), 404)
  type St = 'pending' | 'approved' | 'denied' | 'done' | 'expired'
  let status = (doc.status || 'pending') as St
  const expired = status === 'pending' ? Date.parse(doc.expiresAt) < Date.now() : status === 'approved' ? Date.parse(doc.decidedAt || '') + APPROVED_TTL < Date.now() : false
  if (expired || (status === 'approved' && !doc.member)) {
    status = 'expired'
    await ctx.payload.update({ collection: 'password-resets', id, data: { status }, overrideAccess: true })
  }
  return { doc, status }
}

/** The member's browser asks how its request is going: pending | approved | denied | done | expired. */
export async function resetStatus(ctx: Ctx, b: Body) {
  const { doc, status } = await loadReset(ctx, b)
  return { status, email: doc.email }
}

/** Approved request → set the new password, unlock the account and sign in. */
export async function resetPassword(ctx: Ctx, b: Body) {
  const { doc, status } = await loadReset(ctx, b)
  if (status !== 'approved' || !doc.member) throw new ChatError(ctx.t('auth.err.resetInvalid'), 403)
  const password = str(b.password, 200)
  if (password.length < 8) throw new ChatError(ctx.t('auth.err.password'))
  const memberId = typeof doc.member === 'object' ? doc.member.id : doc.member
  const m = await ctx.payload.update({ collection: 'members', id: memberId, data: { password }, overrideAccess: true })
  try {
    await ctx.payload.unlock({ collection: 'members', data: { email: m.email } as never, overrideAccess: true })
  } catch {}
  await ctx.payload.update({ collection: 'password-resets', id: doc.id, data: { status: 'done' }, overrideAccess: true })
  return logIn(ctx, { email: m.email, password })
}

/* ---------- people: search, chat requests (member → member, consent first) ---------- */
const PM_PENDING_MAX = 10 // open requests a member may have waiting at once
const PM_DAY_MAX = 20 // requests a member may send per 24 h
const PM_RETRY_MS = 7 * 86400e3 // after a decline, wait a week before asking the same person again

/** Find members by username (signed-in viewers only). */
export async function people(ctx: Ctx, b: Body) {
  if (!ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  // new people are found by their @username only ("@ana" or "ana"), never by their name: a name finds only the chats
  // and contacts the phone already has (it searches those itself)
  const q = str(b.q, 40).trim().toLowerCase().replace(/^@+/, '')
  if (q.length < 2 || !/^[a-z0-9_]+$/.test(q)) return { people: [] }
  // a member whose role can't start private chats can't look people up — except an admin of a room, to invite them to it
  if (ctx.viewer.kind === 'member' && !ctx.perms.privateChats) {
    const acc = b.room ? await roomAccess(ctx.payload, ctx.viewer, str(b.room, 40)) : null
    if (!acc?.isAdmin) return { people: [] }
  }
  const res = await ctx.payload.find({
    collection: 'members',
    where: { and: [
      { username: { like: q } },
      { status: { not_equals: 'banned' } }, { id: { not_equals: ctx.viewer.uid } },
    ] },
    limit: 20,
    depth: 0,
    overrideAccess: true,
    select: { displayName: true },
  })
  const ids = res.docs.map((m) => String(m.id))
  const profs = await profilesFor(ctx.payload, ids)
  return { people: ids.map((uid) => ({ uid, ...profs[uid] })), profiles: profs }
}

export async function chatRequest(ctx: Ctx, b: Body) {
  needPoster(ctx)
  if (ctx.viewer.kind !== 'member') throw new ChatError(ctx.t('pm.err.staff'), 403)
  if (!ctx.perms.privateChats) throw new ChatError(ctx.t('roles.err.noPrivateChats'), 403)
  const me = ctx.viewer.uid as string
  const to = str(b.to, 40)
  if (!isObjectId(to) || to === me) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const target = await ctx.payload.findByID({ collection: 'members', id: to, depth: 0, overrideAccess: true, disableErrors: true })
  if (!target || target.status === 'banned') throw new ChatError(ctx.t('pm.err.unavailable'), 404)
  const note = str(b.note, 140).trim()
  if (note) {
    const problem = checkText(ctx, await chatConfig(ctx.payload), note)
    if (problem) throw new ChatError(problem)
  }
  const pair = await findPair(ctx.payload, me, to)
  if (pair) {
    if (pair.status === 'accepted') return { status: 'accepted' }
    if (pair.status === 'blocked') throw new ChatError(ctx.t('pm.err.unavailable'), 403)
    if (pair.status === 'pending') {
      // they already asked me: asking back = accepting
      if (String(pair.to) === me) { await ctx.payload.update({ collection: 'chat-requests', id: pair.id, data: { status: 'accepted', respondedAt: new Date().toISOString() }, overrideAccess: true }); return { status: 'accepted' } }
      return { status: 'pending-out' }
    }
    if (pair.status === 'declined' && String(pair.from) === me && Date.parse(pair.respondedAt || pair.updatedAt) + PM_RETRY_MS > Date.now()) throw new ChatError(ctx.t('pm.err.tooSoon'), 429)
  }
  const [open, today] = await Promise.all([
    ctx.payload.count({ collection: 'chat-requests', where: { and: [{ from: { equals: me } }, { status: { equals: 'pending' } }] }, overrideAccess: true }),
    ctx.payload.count({ collection: 'chat-requests', where: { and: [{ from: { equals: me } }, { updatedAt: { greater_than: new Date(Date.now() - 86400e3).toISOString() } }] }, overrideAccess: true }),
  ])
  if (open.totalDocs >= PM_PENDING_MAX || today.totalDocs >= PM_DAY_MAX) throw new ChatError(ctx.t('pm.err.tooMany'), 429)
  // what they chose (in the chat): ask first → a request · anyone → the chat opens at once · nobody → no new private chats
  const policy = target.pmPolicy || 'request'
  if (policy === 'nobody') throw new ChatError(ctx.t('pm.err.closed'), 403)
  const direct = policy === 'everyone'
  const data = { from: me, to, status: (direct ? 'accepted' : 'pending') as 'accepted' | 'pending', note: note || null, blockedBy: null, respondedAt: direct ? new Date().toISOString() : null }
  if (pair) await ctx.payload.update({ collection: 'chat-requests', id: pair.id, data, overrideAccess: true })
  else await ctx.payload.create({ collection: 'chat-requests', data: { ...data, pairKey: pairKey(me, to) }, overrideAccess: true })
  if (!direct) void tellRequested(ctx.payload, me, to)   // (one that was already waiting came back above: it is told once)
  return { status: direct ? 'accepted' : 'pending-out' }
}

/** accept | decline | block (incoming request or an open chat) | cancel (my own request) | unblock. */
export async function chatRespond(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member') throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const me = ctx.viewer.uid as string
  const other = str(b.uid, 40)
  const action = str(b.action, 10)
  if (!isObjectId(other)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const pair = await findPair(ctx.payload, me, other)
  if (!pair) throw new ChatError(ctx.t('pm.err.gone'), 404)
  const incoming = String(pair.to) === me
  const now = new Date().toISOString()
  const set = (data: Record<string, unknown>) => ctx.payload.update({ collection: 'chat-requests', id: pair.id, data, overrideAccess: true })
  if (action === 'accept' && pair.status === 'pending' && incoming) await set({ status: 'accepted', respondedAt: now })
  else if (action === 'decline' && pair.status === 'pending' && incoming) await set({ status: 'declined', respondedAt: now })
  else if (action === 'cancel' && pair.status === 'pending' && !incoming) await ctx.payload.delete({ collection: 'chat-requests', id: pair.id, overrideAccess: true })
  else if (action === 'block' && pair.status !== 'blocked') await set({ status: 'blocked', blockedBy: me, respondedAt: now })
  else if (action === 'unblock' && pair.status === 'blocked' && String(pair.blockedBy) === me) await ctx.payload.delete({ collection: 'chat-requests', id: pair.id, overrideAccess: true })
  else throw new ChatError(ctx.t('pm.err.gone'), 409)
  return {}
}

export { relView }

/* ---------- groups & channels ---------- */
/** Rooms this viewer sees + recent messages of the ones they can read (skipping rooms the browser already has). */
async function groupsWithMessages(ctx: Ctx, have: string[]) {
  const groups = await roomsFor(ctx.payload, ctx.viewer)
  const policy = await mediaPolicy(ctx.payload), mine = new Set(groups.filter((g) => g.status === 'member').map((g) => g.id))
  const gMsgs: Record<string, ReturnType<typeof toWire>[]> = {}
  await Promise.all(groups.filter((g) => g.canRead && !have.includes(g.id)).slice(0, 30).map(async (g) => {
    const lines = linesWhere(ctx.viewer, { member: g.status === 'member', admin: g.isAdmin }, !!g.contact)
    const res = await ctx.payload.find({ collection: 'chat-messages', where: { and: [{ room: { equals: groupRoom(g.id) } }, { deleted: { not_equals: true } }, ...(lines ? [lines] : [])] }, sort: '-createdAt', limit: PAGE, depth: 0, overrideAccess: true })
    const imgs = await imagesFor(ctx.payload, res.docs)
    gMsgs[g.id] = res.docs.map((d) => lockWire(toWire(d, imgs), ctx.viewer, policy, mine)).reverse()
  }))
  return { groups, gMsgs }
}

/** The browser asks again after a 'groups' event (a room or a membership changed). */
export async function groups(ctx: Ctx, b: Body) {
  const have = Array.isArray(b.have) ? (b.have as unknown[]).map(String).slice(0, 200) : []
  const r = await groupsWithMessages(ctx, have)
  const ids = Object.values(r.gMsgs).flat().flatMap((m) => [m.by, m.reply?.by, m.sys?.uid])
  return { ...r, profiles: await profilesFor(ctx.payload, ids) }
}

/** A refused question / answer as a translated message. */
function questionError(ctx: Ctx, e: unknown): never {
  if (e instanceof QuestionError) throw new ChatError(ctx.t('rooms.err.q.' + e.code, { n: e.n ?? '' }))
  throw e
}
/** The member's answers to the room's questions (required ones must be there). */
async function checkedAnswers(ctx: Ctx, questions: ReturnType<typeof questionsOf>, raw: unknown) {
  if (!questions.length) return undefined
  const cfg = await chatConfig(ctx.payload)
  try { return cleanAnswers(questions, raw, (t) => checkText(ctx, cfg, t)) } catch (e) { questionError(ctx, e) }
}

/** join: open → member · request → asks the team · invited → accepts the invite. With the answers to the room's questions. */
export async function groupJoin(ctx: Ctx, b: Body) {
  needPoster(ctx)
  if (ctx.viewer.kind !== 'member') return {}
  const acc = await roomAccess(ctx.payload, ctx.viewer, str(b.id, 40))
  if (!acc) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
  if (acc.status === 'member') return { status: 'member' }
  const next = acc.room.join === 'open' || acc.status === 'invited' ? 'member' : acc.room.join === 'request' ? 'requested' : null
  if (!next) throw new ChatError(ctx.t(forKind(acc.room, 'groups.err.inviteOnly')), 403)
  const answers = await checkedAnswers(ctx, acc.questions, b.answers)
  if (next === 'member' && acc.room.e2ee) await e2eeRoomFull(ctx, String(acc.room.id))
  const me = ctx.viewer.uid as string, had = await setMembership(ctx.payload, String(acc.room.id), me, next, answers)
  if (next === 'member' && had.was !== 'member') await roomLine(ctx.payload, acc.room, { uid: me }, had.was === 'invited' && had.invitedBy ? { k: 'invited', uid: had.invitedBy } : { k: 'joined' })
  return { status: next }
}

/** an encrypted group holds at most E2EE_GROUP_MAX members (each sender key is sealed for every member) */
async function e2eeRoomFull(ctx: Ctx, id: string) {
  const n = await ctx.payload.count({ collection: 'chat-room-members', where: { and: [{ room: { equals: id } }, { status: { equals: 'member' } }] }, overrideAccess: true })
  if (n.totalDocs >= E2EE_GROUP_MAX) throw new ChatError(ctx.t('e2ee.err.groupFull', { n: E2EE_GROUP_MAX }), 409)
}

/** A member (or someone waiting to be accepted) answers / changes their answers to the room's questions. */
export async function groupAnswers(ctx: Ctx, b: Body) {
  needPoster(ctx)
  if (ctx.viewer.kind !== 'member') return {}
  const acc = await roomAccess(ctx.payload, ctx.viewer, str(b.id, 40))
  if (!acc || (acc.status !== 'member' && acc.status !== 'requested')) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
  const answers = await checkedAnswers(ctx, acc.questions, b.answers)
  if (answers) await setMembership(ctx.payload, String(acc.room.id), ctx.viewer.uid as string, acc.status, answers)
  return {}
}

/** leave the room / cancel my request / decline an invite. */
export async function groupLeave(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member') return {}
  const id = str(b.id, 40)
  if (!isObjectId(id)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const me = ctx.viewer.uid as string, had = await setMembership(ctx.payload, id, me, null)
  if (had.was === 'member') {
    const room = await ctx.payload.findByID({ collection: 'chat-rooms', id, depth: 0, overrideAccess: true, disableErrors: true })
    if (room) await roomLine(ctx.payload, room, { uid: me }, { k: 'left' })
  }
  return {}
}

/** Add a new account to every room with "auto-add new members". */
export async function autoJoin(payload: Payload, memberId: string) {
  const rooms = await payload.find({ collection: 'chat-rooms', where: { and: [{ autoAdd: { equals: true } }, { active: { equals: true } }] }, pagination: false, depth: 0, overrideAccess: true })
  for (const r of rooms.docs) await setMembership(payload, String(r.id), memberId, 'member')
}

/* ---------- rooms made by members (rights come from their role) ---------- */
const JOINS = ['open', 'request', 'invite']
/** the text for a group; for a channel, its own (packages/shared/room-key.ts) */
const forKind = (room: { kind?: string | null }, key: string) => roomKey(en, room.kind, key)
/** who does it, for the room's lines */
const doer = (ctx: Ctx) => (ctx.viewer.uid ? { uid: ctx.viewer.uid, staff: ctx.viewer.kind === 'staff' } : null)
async function adminOf(ctx: Ctx, id: unknown, ownerOnly = false) {
  const acc = await roomAccess(ctx.payload, ctx.viewer, str(id, 40))
  if (!acc || !(ownerOnly ? acc.isOwner || ctx.viewer.kind === 'staff' : acc.isAdmin)) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  return acc
}
/** a group's own choices: who writes, who sends links (a channel has none: its admins do both) */
function policies(kind: string, b: Body) {
  const of = (v: unknown): 'everyone' | 'admins' | undefined => (v === 'everyone' || v === 'admins' ? v : undefined), post = of(b.post), links = of(b.links)
  return kind === 'channel' ? {} : { ...(post ? { postPolicy: post } : {}), ...(links ? { linkPolicy: links } : {}) }
}
async function roomFields(ctx: Ctx, b: Body, kindAllowed: (k: string) => boolean) {
  const cfg = await chatConfig(ctx.payload)
  const kind = b.kind === 'channel' ? 'channel' : 'group'
  const name = str(b.name, 100).trim().replace(/\s+/g, ' ')
  if (name.length < 2 || name.length > 60) throw new ChatError(ctx.t(forKind({ kind }, 'rooms.err.name')))
  for (const t of [name, str(b.description, 300), str(b.rules, 1000)]) { const bad = t && checkText(ctx, cfg, t); if (bad) throw new ChatError(bad) }
  if (!kindAllowed(kind)) throw new ChatError(ctx.t(forKind({ kind }, 'rooms.err.kind')), 403)
  const join = JOINS.includes(String(b.join)) ? String(b.join) : 'open'
  const visibility = b.visibility === 'members' || b.visibility === 'hidden' ? b.visibility : 'public'
  const gradient = isGradient(b.gradient) ? { gradient: b.gradient } : {}
  // questions asked when joining: only when sent (an older page without the editor keeps the room's questions)
  let questions = {}
  // its own blocked words: only when sent (one per line / comma-separated, or a list)
  const words = b.bannedWords !== undefined ? { bannedWords: cleanWords(b.bannedWords) } : {}
  if (Array.isArray(b.questions)) { try { questions = { questions: cleanQuestions(b.questions, (t) => checkText(ctx, cfg, t)) } } catch (e) { questionError(ctx, e) } }
  return { ...questions, ...words, name, description: str(b.description, 300).trim(), rules: str(b.rules, 1000).trim(), kind: kind as 'group' | 'channel', join: join as 'open' | 'request' | 'invite', visibility: visibility as 'public' | 'members' | 'hidden', preview: b.preview === true || b.preview === 'true', allowForward: !(b.forward === false || b.forward === 'false'), ...(b.contact === undefined || b.contact === null ? {} : { memberContact: b.contact === true || b.contact === 'true' }), ...policies(kind, b), ...gradient }   // (forwarding: on unless turned off; the rest only when sent: an older app keeps what the room has)
}

export async function roomCreate(ctx: Ctx, b: Body) {
  needPoster(ctx)
  const p = ctx.perms
  if (!p.createGroups && !p.createChannels) throw new ChatError(ctx.t('rooms.err.noRight'), 403)
  const data = await roomFields(ctx, b, (k) => (k === 'channel' ? p.createChannels : p.createGroups))
  let owner: string | undefined
  if (ctx.viewer.kind === 'member') {
    owner = ctx.viewer.uid as string
    const owned = await ctx.payload.count({ collection: 'chat-rooms', where: { and: [{ owner: { equals: owner } }, { active: { equals: true } }] }, overrideAccess: true })
    if (owned.totalDocs >= p.maxRooms) throw new ChatError(ctx.t('rooms.err.max', { n: p.maxRooms }), 429)
  }
  // end-to-end encrypted: chosen when it is made, only for a private group (asked to join or invited, not listed for
  // everyone); nobody reads before joining, and the team can't moderate its messages
  const e2ee = b.e2ee === true || b.e2ee === 'true'
  if (e2ee && (data.kind !== 'group' || data.join === 'open' || data.visibility === 'public')) throw new ChatError(ctx.t('e2ee.err.groupKind'))
  const room = await ctx.payload.create({
    collection: 'chat-rooms', overrideAccess: true,
    // (a new group: its members see and can write to each other unless it says otherwise; a channel's followers never see each other)
    data: { ...(data.kind === 'group' ? { memberContact: true } : {}), ...data, ...(e2ee ? { e2ee: true, preview: false } : {}), autoAdd: false, active: true, order: 100, ...(owner ? { owner } : { createdBy: ctx.staff?.id }) },
  })
  if (owner) { await setMembership(ctx.payload, String(room.id), owner, 'member'); await setRoomAdmin(ctx.payload, String(room.id), owner, true) }
  await roomLine(ctx.payload, room, doer(ctx), { k: 'created' })
  return { id: String(room.id) }
}

export async function roomUpdate(ctx: Ctx, b: Body) {
  const acc = await adminOf(ctx, b.id)
  // a group stays a group and a channel a channel: they work differently (who posts, what its people were told when they joined)
  const kind = acc.room.kind || 'group'
  if (b.kind !== undefined && b.kind !== null && b.kind !== kind) throw new ChatError(ctx.t('rooms.err.kindFixed'))
  const data = await roomFields(ctx, { ...b, kind }, () => true)
  // an encrypted group stays a private group (it can't be opened up: its messages can't be shown to non-members)
  if (acc.room.e2ee && (data.kind !== 'group' || data.join === 'open' || data.visibility === 'public' || data.preview)) throw new ChatError(ctx.t('e2ee.err.groupKind'))
  await ctx.payload.update({ collection: 'chat-rooms', id: acc.room.id, data, overrideAccess: true })
  await roomChanged(ctx.payload, acc.room, data, doer(ctx))
  return {}
}

/** archive (hidden, history kept) or delete (room + members + messages). Owner (or the team) only. */
export async function roomRemove(ctx: Ctx, b: Body) {
  const acc = await adminOf(ctx, b.id, true)
  const id = String(acc.room.id)
  await endRoomCall(ctx.payload, id)   // (while its members are still known: they are told)
  if (b.mode === 'delete') {
    await ctx.payload.delete({ collection: 'chat-room-members', where: { room: { equals: id } }, overrideAccess: true })
    await ctx.payload.delete({ collection: 'chat-messages', where: { room: { equals: groupRoom(id) } }, overrideAccess: true })
    await shredRoom(ctx.payload, groupRoom(id))   // its conversation key goes too: nothing of it can ever be read again
    await ctx.payload.delete({ collection: 'chat-rooms', id, overrideAccess: true })
  } else await ctx.payload.update({ collection: 'chat-rooms', id, data: { active: false }, overrideAccess: true })
  return {}
}

/** Members of a room, for its admins (members, waiting, invited; who is admin; who owns it). */
export async function roomMembers(ctx: Ctx, b: Body) {
  const acc = await adminOf(ctx, b.id)
  const res = await ctx.payload.find({ collection: 'chat-room-members', where: { room: { equals: acc.room.id } }, sort: '-updatedAt', pagination: false, depth: 0, overrideAccess: true })
  const owner = acc.room.owner ? String(typeof acc.room.owner === 'object' ? acc.room.owner.id : acc.room.owner) : null
  // with their answers to the room's questions (admins see every answer, also of questions without a badge)
  const list: { uid: string; status: string; admin: boolean; owner: boolean; team?: boolean; answers?: Record<string, string> }[] = res.docs.map((d) => ({ uid: String(d.member), status: d.status, admin: !!d.admin, owner: String(d.member) === owner, answers: answersOf(d) }))
  // a room made by the team: its creator (a back-office account) is shown as the owner, first in the list
  const creator = teamCreatorOf(acc.room)
  const profiles = await profilesFor(ctx.payload, [...list.map((x) => x.uid), ...(creator ? [creator] : [])])
  if (creator && profiles[creator]) list.unshift({ uid: creator, status: 'member', admin: true, owner: true, team: true })
  return { list, owner: owner || creator, profiles, questions: acc.questions }
}

/**
 * Group info for anyone who may see the room (members, people invited, and — for open / ask-to-join rooms — anyone):
 * name, description, rules, how to join, and the members with their role. Pending requests / invites stay admin-only.
 */
export async function roomInfo(ctx: Ctx, b: Body) {
  const acc = await roomAccess(ctx.payload, ctx.viewer, str(b.id, 40))
  if (!acc) throw new ChatError(ctx.t('chat.err.notAllowed'), 404)
  const r = acc.room, id = String(r.id)
  const owner = r.owner ? String(typeof r.owner === 'object' ? r.owner.id : r.owner) : null, creator = teamCreatorOf(r)
  const res = await ctx.payload.find({ collection: 'chat-room-members', where: { and: [{ room: { equals: id } }, { status: { equals: 'member' } }] }, sort: 'createdAt', pagination: false, depth: 0, overrideAccess: true })
  type Row = { uid: string; role: 'owner' | 'admin' | 'member'; team?: boolean }
  const all: Row[] = res.docs.map((d) => { const uid = String(d.member); return { uid, role: uid === owner ? 'owner' : d.admin ? 'admin' : 'member' } })
  // members may not reach each other here (the group's choice, off by default): a member sees the admins and themself,
  // not the other members (their admins see everyone)
  const open = r.memberContact === true || acc.isAdmin
  const list = open ? all : all.filter((x) => x.role !== 'member' || x.uid === ctx.viewer.uid)
  const profiles = await profilesFor(ctx.payload, [...list.map((x) => x.uid), ...(creator ? [creator] : [])])
  if (creator && profiles[creator]) list.unshift({ uid: creator, role: 'owner', team: true })
  const rank = { owner: 0, admin: 1, member: 2 }
  list.sort((a, c) => rank[a.role] - rank[c.role])
  return {
    id, name: r.name, description: r.description || '', rules: r.rules || '', kind: r.kind || 'group', join: r.join || 'open',
    createdAt: r.createdAt, members: list.filter((x) => profiles[x.uid]), profiles, count: all.length + (creator ? 1 : 0), contact: open,
  }
}

/** The room's picture (owner / admins / the team): a photo (multipart "file", square-cropped), or "remove" = back to its colours. */
export async function roomPhoto(ctx: Ctx, form: FormData) {
  const acc = await adminOf(ctx, String(form.get('id') || ''))
  const id = String(acc.room.id), old = acc.room.photo
  if (form.get('remove')) {
    await ctx.payload.update({ collection: 'chat-rooms', id, data: { photo: null }, overrideAccess: true })
    if (old) { await dropMedia(ctx.payload, old); await roomLine(ctx.payload, acc.room, doer(ctx), { k: 'photo', off: true }) }
    return { photo: null }
  }
  const file = form.get('file')
  let mid
  try { mid = await storeAvatar(ctx.payload, file instanceof File ? file : (null as unknown as File), 'room-' + id) }
  catch (e) { if (e instanceof AvatarError) throw new ChatError(ctx.t(e.message === 'tooBig' ? 'auth.err.photoTooBig' : 'auth.err.photoType')); throw e }
  await ctx.payload.update({ collection: 'chat-rooms', id, data: { photo: mid }, overrideAccess: true })
  if (old) await dropMedia(ctx.payload, old)
  // (the picture chosen while it is made comes right after it: "created" says it all)
  if (old || Date.now() - Date.parse(acc.room.createdAt) > 60_000) await roomLine(ctx.payload, acc.room, doer(ctx), { k: 'photo' })
  const m = await ctx.payload.findByID({ collection: 'media', id: mid, depth: 0, overrideAccess: true })
  return { photo: m.url || null }
}

/** The room's colours (shown when it has no photo). */
export async function roomColor(ctx: Ctx, b: Body) {
  const acc = await adminOf(ctx, b.id)
  if (!isGradient(b.gradient)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  await ctx.payload.update({ collection: 'chat-rooms', id: acc.room.id, data: { gradient: b.gradient }, overrideAccess: true })
  return {}
}

/** invite · accept · decline · remove · admin · unadmin (admin rights: owner / the team only). */
export async function roomMember(ctx: Ctx, b: Body) {
  const action = str(b.action, 12), uid = str(b.uid, 40)
  const acc = await adminOf(ctx, b.id, action === 'admin' || action === 'unadmin')
  if (!isObjectId(uid)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const id = String(acc.room.id), owner = acc.room.owner ? String(typeof acc.room.owner === 'object' ? acc.room.owner.id : acc.room.owner) : null
  if (uid === owner && action !== 'invite') throw new ChatError(ctx.t('rooms.err.owner'), 403)
  if (action === 'invite') {
    const target = await ctx.payload.findByID({ collection: 'members', id: uid, depth: 0, overrideAccess: true, disableErrors: true })
    if (!target || target.status === 'banned') throw new ChatError(ctx.t('pm.err.unavailable'), 404)
    const who = { uid: ctx.viewer.uid as string, staff: ctx.viewer.kind === 'staff' }
    if (!(await mayInvite(ctx.payload, who, uid))) throw new ChatError(ctx.t('pm.err.unavailable'), 403)
    const cur = (await roomAccess(ctx.payload, { kind: 'member', uid }, id))?.status
    if (cur === 'requested' && acc.room.e2ee) await e2eeRoomFull(ctx, id)
    if (cur === 'requested') await letIn(ctx.payload, acc.room, uid, doer(ctx))
    else if (cur !== 'member') {
      await setMembership(ctx.payload, id, uid, 'invited', undefined, who.uid)
      if (cur !== 'invited') await tellInvited(ctx.payload, acc.room, uid, who)   // (src/chat/invites.ts)
    }
  } else if (action === 'accept') {
    if (acc.room.e2ee) await e2eeRoomFull(ctx, id)
    await letIn(ctx.payload, acc.room, uid, doer(ctx))
  }
  else if (action === 'decline' || action === 'remove') await takeOut(ctx.payload, acc.room, uid, doer(ctx))
  else if (action === 'admin' || action === 'unadmin') {
    const was = (await ctx.payload.find({ collection: 'chat-room-members', where: { key: { equals: `${id}_${uid}` } }, limit: 1, depth: 0, overrideAccess: true })).docs[0]?.admin
    if (!(await setRoomAdmin(ctx.payload, id, uid, action === 'admin'))) throw new ChatError(ctx.t(forKind(acc.room, 'rooms.err.notMember')))
    if (!!was !== (action === 'admin')) await roomLine(ctx.payload, acc.room, doer(ctx), { k: 'admin', uid, ...(was ? { off: true } : {}) })
  }
  else throw new ChatError(ctx.t('chat.err.notAllowed'))
  return {}
}

/* ---------- delivery / read receipts (one-to-one chats only) ---------- */
type Receipt = { room: string; reader: string; delivered: number; read: number }
const asReceipt = (d: { room: string; reader: string; delivered?: number | null; read?: number | null }): Receipt => ({ room: d.room, reader: d.reader, delivered: d.delivered || 0, read: d.read || 0 })

/** The stored room and the reader name for a browser room id, or null when it is not a one-to-one chat of this viewer. */
async function receiptTarget(ctx: Ctx, room: string): Promise<{ room: string; reader: string; other: string[]; group?: string } | null> {
  const uid = ctx.viewer.uid
  if (!uid) return null
  // groups & channels: only their members leave receipts (not visitors of an open group, not the team)
  const gid = groupIdOf(room)
  if (gid) {
    const acc = await roomAccess(ctx.payload, ctx.viewer, gid)
    if (!acc) return null
    // members; and the team account that made a team room (it is part of it). Other team accounts don't count.
    const inIt = ctx.viewer.kind === 'member' ? acc.status === 'member' : teamCreatorOf(acc.room) === uid
    return inIt ? { room, reader: uid, other: [], group: gid } : null
  }
  if (ctx.viewer.kind === 'member') {
    if (room === 'support') return { room: 'dm:' + uid, reader: uid, other: ['team'] }
    if (room.startsWith('pm:') && isObjectId(room.slice(3)) && room.slice(3) !== uid) return { room: pmRoom(uid, room.slice(3)), reader: uid, other: [room.slice(3)] }
    return null
  }
  if (ctx.viewer.kind === 'staff' && room.startsWith('sup:') && isObjectId(room.slice(4))) return { room: 'dm:' + room.slice(4), reader: 'team', other: [room.slice(4)] }
  return null
}

async function receiptsOff(payload: Payload, uid: string) {
  const m = await payload.findByID({ collection: 'members', id: uid, depth: 0, overrideAccess: true, disableErrors: true, select: { readReceipts: true } })
  return m?.readReceipts === false
}

/** What the OTHER side has received / seen in this viewer's one-to-one chats (for the ticks on their own messages). */
async function receiptsFor(ctx: Ctx): Promise<Receipt[]> {
  const uid = ctx.viewer.uid
  if (!uid) return []
  const where = ctx.viewer.kind === 'staff'
    ? { and: [{ room: { like: 'dm:' } }, { reader: { not_equals: 'team' } }] }
    : { or: [{ and: [{ room: { equals: 'dm:' + uid } }, { reader: { equals: 'team' } }] }, { and: [{ room: { like: uid } }, { room: { like: 'pm:' } }, { reader: { not_equals: uid } }] }] }
  const res = await ctx.payload.find({ collection: 'chat-receipts', where: where as never, sort: '-updatedAt', limit: 500, depth: 0, overrideAccess: true })
  const out = res.docs.map(asReceipt)
  // groups & channels this viewer belongs to (the team: all of them): the current members' positions
  const rooms = await ctx.payload.find({ collection: 'chat-rooms', where: { active: { equals: true } }, pagination: false, depth: 0, overrideAccess: true, select: { name: true } })
  for (const r of rooms.docs) {
    const gid = String(r.id), members = await participantUids(ctx.payload, gid)
    if (ctx.viewer.kind !== 'staff' && !members.includes(uid)) continue
    const g = await ctx.payload.find({ collection: 'chat-receipts', where: { and: [{ room: { equals: groupRoom(gid) } }, { reader: { in: members.filter((m) => m !== uid) } }] }, pagination: false, depth: 0, overrideAccess: true })
    out.push(...g.docs.map(asReceipt))
  }
  return out
}

/**
 * The viewer's device RECEIVED (kind 'delivered') or SAW (kind 'read') a one-to-one chat up to message time `ts`.
 * Batched: { items: [{ room, kind, ts }] }. Positions only move forward; read implies delivered. The other side is told live.
 */
export async function receipt(ctx: Ctx, b: Body) {
  const items = Array.isArray(b.items) ? (b.items as Body[]).slice(0, 50) : [b]
  const now = Date.now() + 5000
  for (const it of items) {
    let kind = it.kind === 'read' ? 'read' : 'delivered'
    const ts = Math.min(now, Math.floor(Number(it.ts) || 0))
    const t = await receiptTarget(ctx, str(it.room, 40))
    if (!t || ts <= 0) continue
    if (t.room.startsWith('pm:')) { const pair = await findPair(ctx.payload, ctx.viewer.uid as string, t.other[0]); if (!pair || pair.status !== 'accepted') continue }
    // a private chat: "read" only when both have read receipts on (src/chat/privacy.ts)
    if (kind === 'read' && t.room.startsWith('pm:') && (ctx.member?.readReceipts === false || (await receiptsOff(ctx.payload, t.other[0])))) kind = 'delivered'
    const key = t.room + '|' + t.reader
    const found = await ctx.payload.find({ collection: 'chat-receipts', where: { key: { equals: key } }, limit: 1, depth: 0, overrideAccess: true })
    const cur = found.docs[0]
    const delivered = Math.max(cur?.delivered || 0, ts), read = kind === 'read' ? Math.max(cur?.read || 0, ts) : cur?.read || 0
    if (cur && delivered === (cur.delivered || 0) && read === (cur.read || 0)) continue
    const doc = cur
      ? await ctx.payload.update({ collection: 'chat-receipts', id: cur.id, data: { delivered, read }, overrideAccess: true })
      : await ctx.payload.create({ collection: 'chat-receipts', data: { key, room: t.room, reader: t.reader, delivered, read }, overrideAccess: true })
    const ev = { type: 'receipt' as const, receipt: asReceipt(doc as never) }
    // tell the other side (the two members of a private chat; the member + the team for a direct chat; a group's members + the team)
    if (t.group) broadcast(ev as never, { staff: true, uids: [...(await participantUids(ctx.payload, t.group))] })
    else if (t.room.startsWith('pm:')) broadcast(ev as never, { uids: [t.other[0]] })
    else if (t.reader === 'team') broadcast(ev as never, { uids: [t.other[0]] })
    else broadcast(ev as never, { staff: true })
  }
  return {}
}

/* ---------- personal stickers (only their owner sees them; stickers for everyone: back office → Stickers) ---------- */
const MAX_OWN_STICKERS = 60
const needUid = (ctx: Ctx) => { if (!ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401); return ctx.viewer.uid }
/** C8 A sticker on its own: one of the team's (back office → Stickers) or one of mine. Same rules as a text
 *  message (who may post where, slow mode, replies); `url` as `config.stickers` / `stickers` give it. */
export async function sendSticker(ctx: Ctx, b: Body) {
  const url = str(b.url, 500).trim()
  if (!url) throw new ChatError(ctx.t('chat.err.sticker'))
  const p = await prepareSend(ctx, b, '')
  const team = await ctx.payload.find({ collection: 'stickers', where: { active: { equals: true } }, pagination: false, depth: 1, overrideAccess: true })
  let ok = team.docs.some((d) => d.image && typeof d.image === 'object' && (d.image as { url?: string }).url === url)
  if (!ok && ctx.viewer.uid) {
    const mine = await ctx.payload.find({ collection: 'member-stickers', where: { owner: { equals: ctx.viewer.uid } }, limit: MAX_OWN_STICKERS, depth: 0, overrideAccess: true })
    ok = mine.docs.some((d) => d.url === url)
  }
  if (!ok) throw new ChatError(ctx.t('chat.err.sticker'), 404)
  return createMessage(ctx, b, p, '', undefined, undefined, { sticker: url })
}

export async function myStickers(ctx: Ctx) {
  const uid = needUid(ctx)
  const res = await ctx.payload.find({ collection: 'member-stickers', where: { owner: { equals: uid } }, sort: '-createdAt', limit: MAX_OWN_STICKERS, depth: 0, overrideAccess: true })
  return { stickers: res.docs.filter((d) => d.url).map((d) => ({ id: String(d.id), url: d.url as string })) }
}
export async function addSticker(ctx: Ctx, form: FormData) {
  const uid = needUid(ctx)
  const n = await ctx.payload.count({ collection: 'member-stickers', where: { owner: { equals: uid } }, overrideAccess: true })
  if (n.totalDocs >= MAX_OWN_STICKERS) throw new ChatError(ctx.t('pe.err.tooManyStickers', { n: MAX_OWN_STICKERS }), 429)
  const file = form.get('file')
  let data: Buffer
  try {
    if (!(file instanceof File)) throw new AvatarError('missing')
    ;({ data } = await prepareSticker(file))
  } catch (e) {
    if (e instanceof AvatarError) throw new ChatError(ctx.t(e.message === 'tooBig' ? 'chat.err.imageTooBig' : 'auth.err.photoType'))
    throw e
  }
  const doc = await ctx.payload.create({ collection: 'member-stickers', overrideAccess: true, data: { owner: uid }, file: { data, mimetype: 'image/webp', name: `my-sticker-${randomBytes(10).toString('hex')}.webp`, size: data.length } })
  return { sticker: { id: String(doc.id), url: doc.url as string } }
}
export async function removeSticker(ctx: Ctx, b: Body) {
  const uid = needUid(ctx), id = str(b.id, 40)
  if (!isObjectId(id)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const d = await ctx.payload.findByID({ collection: 'member-stickers', id, depth: 0, overrideAccess: true, disableErrors: true })
  if (!d || d.owner !== uid) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  await ctx.payload.delete({ collection: 'member-stickers', id, overrideAccess: true })
  return {}
}

/* ---------- invite links for groups & channels: /<locale>/chat/join-<token> ---------- */
const newInviteToken = () => randomBytes(9).toString('base64url')
/** Owners / co-admins / the team: the room's invite link token (action peek · get (creates) · reset = new link, old one stops · off = no link). */
export async function roomInvite(ctx: Ctx, b: Body) {
  const acc = await adminOf(ctx, b.id)
  const action = str(b.action, 8) || 'get'
  let token = (acc.room as { inviteToken?: string | null }).inviteToken || null
  if (action === 'peek') return { token }   // just look (the members tab), never create
  if (action === 'off') token = null
  else if (action === 'reset' || !token) token = newInviteToken()
  if (token !== ((acc.room as { inviteToken?: string | null }).inviteToken || null)) await ctx.payload.update({ collection: 'chat-rooms', id: acc.room.id, data: { inviteToken: token }, overrideAccess: true })
  return { token }
}
/** The active room an invite link's token opens (null: a wrong, reset or turned-off link, or an archived room). */
async function roomOfLink(ctx: Ctx, token: string) {
  if (!/^[A-Za-z0-9_-]{8,40}$/.test(token)) return null
  const found = await ctx.payload.find({ collection: 'chat-rooms', where: { and: [{ inviteToken: { equals: token } }, { active: { equals: true } }] }, limit: 1, depth: 0, overrideAccess: true })
  return found.docs[0] || null
}
/**
 * What an invite link leads to, to read before joining: the link is the key, as for its preview card (roomCard). How many people
 * are in it, never who. `room: null` when the link doesn't work (not an error: the app tells it from a server without this action).
 */
export async function roomLinkLook(ctx: Ctx, b: Body) {
  const room = await roomOfLink(ctx, str(b.token, 40))
  if (!room) return { room: null }
  const id = String(room.id), photoId = room.photo ? String(typeof room.photo === 'object' ? room.photo.id : room.photo) : null
  const [members, mine, photo] = await Promise.all([
    roomSize(ctx.payload, room),
    ctx.viewer.kind === 'member' ? ctx.payload.count({ collection: 'chat-room-members', where: { and: [{ key: { equals: `${id}_${ctx.viewer.uid}` } }, { status: { equals: 'member' } }] }, overrideAccess: true }) : null,
    photoId ? ctx.payload.findByID({ collection: 'media', id: photoId, depth: 0, overrideAccess: true, disableErrors: true }) : null,
  ])
  return {
    room: {
      id, name: room.name, description: room.description || '', rules: room.rules || '', kind: room.kind || 'group',
      photo: photo?.url || null, gradient: room.gradient || null, members, e2ee: !!room.e2ee,
      joined: ctx.viewer.kind === 'staff' || !!mine?.totalDocs,   // (the team reads every room already)
    },
  }
}
/** Join a group / channel with its invite link (signed-in members). */
export async function roomJoinLink(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind === 'staff') { /* the team reads every room already */ }
  else if (ctx.viewer.kind !== 'member') throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const room = await roomOfLink(ctx, str(b.token, 40))
  if (!room) throw new ChatError(ctx.t('rooms.err.badLink'), 404)
  if (ctx.viewer.kind === 'member') {
    if (ctx.member?.status === 'banned') throw new ChatError(ctx.t('chat.gate.readOnly'), 403)
    if (room.e2ee) await e2eeRoomFull(ctx, String(room.id))
    const me = ctx.viewer.uid as string
    if ((await setMembership(ctx.payload, String(room.id), me, 'member')).was !== 'member') await roomLine(ctx.payload, room, { uid: me }, { k: 'link' })
  }
  return { id: String(room.id), name: room.name }
}

/* ---------- notifications (Web Push, see src/chat/push.ts) ---------- */
function pushOwner(ctx: Ctx) {
  if (!ctx.viewer.uid || ctx.viewer.kind === 'anon') throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return { kind: ctx.viewer.kind as 'member' | 'staff', uid: ctx.viewer.uid }
}
/** the mobile app's device: { native: { kind: 'expo' | 'fcm' | 'apns', token, platform: 'ios' | 'android' } } */
function nativeDevice(ctx: Ctx, b: Body) {
  const n = (b.native || null) as { kind?: unknown; token?: unknown; platform?: unknown; voip?: unknown; draws?: unknown; notes?: unknown } | null
  if (!n || typeof n !== 'object') return null
  const kind = str(n.kind, 10) as NativeKind, token = str(n.token, 4096).trim()
  if (!nativeKinds().includes(kind)) throw new ChatError(ctx.t('push.err.off'), 503)
  if (!validToken(kind, token)) throw new ChatError(ctx.t('push.err.device'))
  const platform: 'ios' | 'android' | undefined = n.platform === 'ios' || n.platform === 'android' ? n.platform : kind === 'apns' ? 'ios' : undefined
  // iPhones: the PushKit token for ringing calls (only with Apple's own service, where the server talks to Apple)
  const voip = str(n.voip, 300).trim()
  if (voip && (kind !== 'apns' || !validToken('apns', voip))) throw new ChatError(ctx.t('push.err.device'))
  // (iPhones show notifications themselves: nothing to draw)
  const android = kind !== 'apns' && kind !== 'expo' && platform !== 'ios'
  return { kind, token, platform, voip: voip || null, draws: n.draws === true && android, notes: n.notes === true && android, endpoint: kind + ':' + token }
}
/** This device wants notifications: keep its subscription (one row per device; a device that changed account moves over).
 *  A browser sends { sub: <its PushSubscription> }, the mobile app { native: { kind, token, platform } }. */
export async function pushSubscribe(ctx: Ctx, b: Body) {
  const o = pushOwner(ctx)
  const dev = nativeDevice(ctx, b)
  const device = o.kind === 'member' ? (await deviceOfSid(ctx.payload, o.uid, ctx.sid))?.deviceId || null : null
  if (dev) {
    const locale = str(b.locale, 10) || 'en'
    const found = await ctx.payload.find({ collection: 'push-subscriptions', where: { endpoint: { equals: dev.endpoint } }, limit: 1, depth: 0, overrideAccess: true })
    const data = { kind: o.kind, uid: o.uid, channel: dev.kind, endpoint: dev.endpoint, token: dev.token, voip: dev.voip, draws: dev.draws, notes: dev.notes, platform: dev.platform, locale, device }
    if (found.docs[0]) await ctx.payload.update({ collection: 'push-subscriptions', id: found.docs[0].id, data, overrideAccess: true })
    else await ctx.payload.create({ collection: 'push-subscriptions', data, overrideAccess: true })
    return {}
  }
  if (!pushPublicKey()) throw new ChatError(ctx.t('push.err.off'), 503)
  const sub = (b.sub || {}) as { endpoint?: unknown; keys?: { p256dh?: unknown; auth?: unknown } }
  const endpoint = str(sub.endpoint, 1000), p256dh = str(sub.keys?.p256dh, 200), auth = str(sub.keys?.auth, 100)
  if (!/^https:\/\//.test(endpoint) || !p256dh || !auth) throw new ChatError(ctx.t('push.err.failed'))
  const locale = str(b.locale, 10) || 'en'
  const found = await ctx.payload.find({ collection: 'push-subscriptions', where: { endpoint: { equals: endpoint } }, limit: 1, depth: 0, overrideAccess: true })
  const data = { kind: o.kind, uid: o.uid, channel: 'web' as const, endpoint, p256dh, auth, locale, device }
  if (found.docs[0]) await ctx.payload.update({ collection: 'push-subscriptions', id: found.docs[0].id, data, overrideAccess: true })
  else await ctx.payload.create({ collection: 'push-subscriptions', data, overrideAccess: true })
  return {}
}
/** This device stops (turned off, or signing out): forget it. */
export async function pushUnsubscribe(ctx: Ctx, b: Body) {
  const n = (b.native || null) as { kind?: unknown; token?: unknown } | null
  const endpoint = n && typeof n === 'object' ? str(n.kind, 10) + ':' + str(n.token, 4096).trim() : str(b.endpoint, 1000)
  if (endpoint) await ctx.payload.delete({ collection: 'push-subscriptions', where: { endpoint: { equals: endpoint } }, overrideAccess: true })
  return {}
}
/** Read / change my notification settings: message text on the lock screen, muted groups. */
export async function pushPrefs(ctx: Ctx, b: Body) {
  const o = pushOwner(ctx), collection = o.kind === 'member' ? 'members' : 'users'
  const me = (await ctx.payload.findByID({ collection, id: o.uid, depth: 0, overrideAccess: true, select: { pushPreview: true, pushMuted: true } })) as { pushPreview?: boolean | null; pushMuted?: unknown }
  let preview = me.pushPreview !== false, muted = Array.isArray(me.pushMuted) ? (me.pushMuted as string[]).filter((r) => typeof r === 'string') : []
  let changed = false
  if (typeof b.preview === 'boolean') { preview = b.preview; changed = true }
  const mute = b.mute as { room?: unknown; on?: unknown } | undefined
  if (mute && typeof mute.room === 'string' && groupIdOf(mute.room)) {
    muted = muted.filter((r) => r !== mute.room); if (mute.on) muted.push(mute.room)
    muted = muted.slice(-200); changed = true
  }
  if (changed) await ctx.payload.update({ collection, id: o.uid, data: { pushPreview: preview, pushMuted: muted }, overrideAccess: true })
  return { preview, muted }
}

/* ---------- forwarding ---------- */
const FORWARD_MAX = 5
/** A chat as the browser names it → the fields a send takes ('pm:<uid>' → pmTo, 'support' → my chat with the team…). */
function targetBody(ctx: Ctx, to: string): Body {
  if (to.startsWith('pm:')) return { pmTo: to.slice(3) }
  if (to === 'support') return { dmTo: ctx.viewer.uid }
  if (to.startsWith('sup:')) return { dmTo: to.slice(4) }
  return { room: to }
}
/**
 * A chat file's bytes (forwarding copies it). Read straight from the file storage through the storage plugin's own handler
 * — no network round trip (fetching our own address failed on some hosts). The caller has already checked that this person
 * may see it. Fallback: fetch it as that person (their session, so the file's access rule applies). Reasons are logged.
 */
async function fileBytes(ctx: Ctx, collection: 'chat-images' | 'chat-voice', filename: string, url: string) {
  const why: string[] = []
  try {
    const up = ctx.payload.collections[collection]?.config.upload
    const handlers = up && typeof up === 'object' ? (up.handlers || []) : []
    if (handlers.length) {
      const req = await createLocalReq({}, ctx.payload)
      for (const h of handlers) {
        const res = (await (h as unknown as (r: unknown, a: unknown) => Promise<Response | void>)(req, { params: { collection, filename }, headers: new Headers() })) || null
        if (res && res.ok) return Buffer.from(await res.arrayBuffer())
        why.push('storage ' + (res ? res.status : 'no answer'))
      }
    } else why.push('no storage handler')
  } catch (e) { why.push('storage: ' + (e as Error).message) }
  for (const base of [`http://127.0.0.1:${process.env.PORT || 3000}`, process.env.NEXT_PUBLIC_SERVER_URL || ''].filter(Boolean)) {
    try {
      const r = await fetch(new URL(url, base), { headers: ctx.auth || {}, signal: AbortSignal.timeout(15000) })
      if (r.ok) return Buffer.from(await r.arrayBuffer())
      why.push(base + ' ' + r.status)
    } catch (e) { why.push(base + ' ' + (e as Error).message) }
  }
  console.error('[chat] forward: could not read ' + collection + '/' + filename + ' — ' + why.join(' · '))
  throw new ChatError(ctx.t('fwd.err.media'))
}
/**
 * Forward one message to up to 5 chats: a copy of its text / picture / voice message, marked "Forwarded". The chat it comes
 * from must allow it (Chat settings → Private chats → Forwarding; each group / channel's "Forwarding"; the team always
 * can), and each target follows the usual rules (who may post there, pictures / voice there, banned content). One
 * forward counts as one message for slow mode. Answers { sent, failed: [{ to, error }] }.
 */
export const FORWARD_MESSAGES_MAX = 30
export async function forward(ctx: Ctx, b: Body) {
  // several messages picked together (`ids`): in their order, and they count as one for slow mode
  const ids = [...new Set((Array.isArray(b.ids) ? b.ids : [b.id]).filter(isObjectId))].slice(0, FORWARD_MESSAGES_MAX)
  if (ids.length < 2) return forwardOne(ctx, { ...b, id: ids[0] ?? b.id }, false)
  let sent = 0
  const failed: { to: string; error: string }[] = []
  for (const id of ids) {
    try {
      const r = await forwardOne(ctx, { ...b, id }, sent > 0)
      sent += r.sent
      failed.push(...r.failed)
    } catch (e) {
      if (!(e instanceof ChatError)) throw e
      failed.push({ to: '', error: e.message })   // (this message can't be forwarded; the others still go)
    }
  }
  return { sent, failed }
}
async function forwardOne(ctx: Ctx, b: Body, more: boolean) {
  needPoster(ctx)
  const src = await loadMessage(ctx, b.id)   // a message this person can see
  const room = String(src.room), gid = groupIdOf(room), cfg = await chatConfig(ctx.payload)
  const gif = cardOf(src).gif
  if (src.once || src.note || src.poll || (src.card && !gif)) throw new ChatError(ctx.t('fwd.err.notAllowed'), 403)
  if (isSealed(src)) throw new ChatError(ctx.t('e2ee.err.forward'), 400)   // the phone forwards it by sealing it again
  if (ctx.viewer.kind !== 'staff') {
    const allowed = room.startsWith('pm:') ? cfg.pmForward
      : gid ? (await ctx.payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true, select: { allowForward: true } }))?.allowForward !== false
      : true
    if (!allowed) throw new ChatError(ctx.t('fwd.err.notAllowed'), 403)
  }
  // its picture / voice message: only when this person may see it, and saving isn't turned off there
  const imgs = await imagesFor(ctx.payload, [src])
  const w = lockWire(toWire(src, imgs), ctx.viewer, await mediaPolicy(ctx.payload), await joinedGroups(ctx.payload, ctx.viewer.kind === 'member' ? ctx.viewer.uid : null))
  if (w.locked || w.expired) throw new ChatError(ctx.t('fwd.err.media'), 403)
  if ((w.image || w.voice) && w.nosave && ctx.viewer.kind !== 'staff') throw new ChatError(ctx.t('fwd.err.noSave'), 403)
  const text = String(src.text || ''), kind: 'photo' | 'voice' | null = w.image ? 'photo' : w.voice ? 'voice' : null
  const sticker = typeof src.sticker === 'string' && src.sticker ? src.sticker : undefined
  if (!text && !kind && !sticker) throw new ChatError(ctx.t('chat.quoteGone'), 404)
  const targets = (Array.isArray(b.to) ? b.to : []).filter((x): x is string => typeof x === 'string' && ROOM_RE.test(x))
  const list = [...new Set(targets)].slice(0, FORWARD_MAX)
  if (!list.length) throw new ChatError(ctx.t('fwd.err.none'))
  // the file, once
  let file: { data: Buffer; mimetype: string; name: string; thumb?: string; duration?: number; peaks?: number[] } | null = null
  if (w.image) {
    const id = String(typeof src.image === 'object' && src.image ? (src.image as { id: string }).id : src.image)
    const im = await ctx.payload.findByID({ collection: 'chat-images', id, depth: 0, overrideAccess: true })
    file = { data: await fileBytes(ctx, 'chat-images', String(im.filename), w.image.url), mimetype: 'image/webp', name: `chat-${randomBytes(12).toString('hex')}.webp`, thumb: im.thumb || '' }
  } else if (w.voice) {
    const id = String(typeof src.voice === 'object' && src.voice ? (src.voice as { id: string }).id : src.voice)
    const v = await ctx.payload.findByID({ collection: 'chat-voice', id, depth: 0, overrideAccess: true })
    const mt = String(v.mimeType || 'audio/webm'), ext = VOICE_TYPES[mt] || 'webm'
    file = { data: await fileBytes(ctx, 'chat-voice', String(v.filename), w.voice.url), mimetype: mt, name: `voice-${randomBytes(12).toString('hex')}.${ext}`, duration: Number(v.duration) || 0, peaks: Array.isArray(v.peaks) ? (v.peaks as number[]) : [] }
  }
  let sent = 0
  const failed: { to: string; error: string }[] = []
  for (const to of list) {
    try {
      const tb = targetBody(ctx, to)
      const p = await prepareSend(ctx, tb, text, { skipSlow: more || sent > 0 })   // (slow mode: the forward counts once)
      let imageId: string | undefined, voiceId: string | undefined
      if (file && ctx.viewer.kind !== 'staff' && p.room !== 'dm:' + ctx.viewer.uid) {
        // pictures / voice there, like sending them yourself
        const pm = p.room.startsWith('pm:')
        const ok = kind === 'photo' ? (pm ? cfg.pmPictures : ctx.perms.sendPictures) : (pm ? cfg.pmVoice : ctx.perms.sendPictures)
        if (!ok) throw new ChatError(ctx.t(kind === 'photo' ? (pm ? 'chat.err.pmPicturesOff' : 'chat.err.imagesDmOnly') : (pm ? 'chat.err.pmVoiceOff' : 'chat.err.voiceNotHere')), 403)
      }
      if (file && roomMedia(await mediaPolicy(ctx.payload), p.room)?.view === 'none') throw new ChatError(ctx.t('chat.err.mediaOff'), 403)
      if (gif) await needPictures(ctx, p.room)
      if (file && kind === 'photo') imageId = String((await ctx.payload.create({ collection: 'chat-images', overrideAccess: true, data: { room: p.room, thumb: file.thumb }, file: { data: file.data, mimetype: file.mimetype, name: file.name, size: file.data.length } })).id)
      if (file && kind === 'voice') voiceId = String((await ctx.payload.create({ collection: 'chat-voice', overrideAccess: true, data: { room: p.room, duration: file.duration, peaks: file.peaks }, file: { data: file.data, mimetype: file.mimetype, name: file.name, size: file.data.length } })).id)
      await createMessage(ctx, tb, p, text, imageId, voiceId, { forwarded: true, sticker, ...(gif ? { card: { gif } } : {}), ...(src.preview ? { preview: src.preview as Record<string, unknown> } : {}) })
      sent++
    } catch (e) {
      failed.push({ to, error: e instanceof ChatError ? e.message : ctx.t('chat.sendFailed') })
    }
  }
  return { sent, failed }
}

/* ---------- who may start a private chat with me ---------- */
/* ---------- my chat list: pinned and archived chats (kept on the account, so every phone shows them) ---------- */
export const MAX_PINS = 5
const CHAT_ID = /^(lounge|support|[0-9a-f]{24}|g:[0-9a-f]{24}|pm:[0-9a-f]{24})$/
const idList = (v: unknown) => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string' && CHAT_ID.test(x)) : [])
function chatPrefsOf(m: { chatPins?: unknown; chatArchive?: unknown; chatFolders?: unknown }) {
  return { pinned: idList(m.chatPins), archived: idList(m.chatArchive), folders: foldersOf(m.chatFolders) }
}

/* I6 chat folders: tabs of my own on the chat list */
export const MAX_FOLDERS = 10
type Folder = { id: string; name: string; rooms: string[] }
function foldersOf(v: unknown): Folder[] {
  if (!Array.isArray(v)) return []
  const out: Folder[] = []
  for (const f of v) {
    if (!f || typeof f !== 'object') continue
    const { id, name, rooms } = f as Record<string, unknown>
    const n = typeof name === 'string' ? name.trim().replace(/\s+/g, ' ').slice(0, 24) : ''
    if (typeof id !== 'string' || !/^[a-z0-9]{1,12}$/.test(id) || !n || out.some((x) => x.id === id)) continue
    out.push({ id, name: n, rooms: [...new Set(idList(rooms))].slice(0, 200) })
    if (out.length >= MAX_FOLDERS) break
  }
  return out
}

/** Replace my folders (the app sends the whole list: create, rename, delete, move a chat in or out). */
export async function chatFolders(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  if (!Array.isArray(b.folders)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  if (b.folders.length > MAX_FOLDERS) throw new ChatError(ctx.t('chat.err.maxFolders', { n: MAX_FOLDERS }))
  const folders = foldersOf(b.folders)
  await ctx.payload.update({ collection: 'members', id: ctx.member.id, data: { chatFolders: folders }, overrideAccess: true })
  return { folders }
}

/** Pin a chat to the top (at most 5) or move it to the archive; `room` is the app conversation id. */
export async function chatPrefs(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const room = str(b.room, 40)
  if (!CHAT_ID.test(room)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  let { pinned, archived } = chatPrefsOf(ctx.member)
  if (typeof b.pin === 'boolean') {
    pinned = pinned.filter((x) => x !== room)
    if (b.pin) {
      if (pinned.length >= MAX_PINS) throw new ChatError(ctx.t('chat.err.maxPins', { n: MAX_PINS }))
      pinned = [room, ...pinned]
      archived = archived.filter((x) => x !== room)   // (a pinned chat is not archived)
    }
  }
  if (typeof b.archive === 'boolean') {
    archived = archived.filter((x) => x !== room)
    if (b.archive) {
      archived = [room, ...archived].slice(0, 500)
      pinned = pinned.filter((x) => x !== room)
    }
  }
  await ctx.payload.update({ collection: 'members', id: ctx.member.id, data: { chatPins: pinned, chatArchive: archived }, overrideAccess: true })
  return { pinned, archived }
}

/** What `hello.me` and `sync.me` say about my own account: name, email, who may message me, pins, archive, folders,
 *  teams. */
export function meOf(member: { displayName?: string | null; email?: string | null; pmPolicy?: string | null; seenPolicy?: string | null; readReceipts?: boolean | null; chatPins?: unknown; chatArchive?: unknown; chatFolders?: unknown; teams?: unknown }) {
  return { name: member.displayName || '', email: member.email || null, pmPolicy: member.pmPolicy || 'request', seen: member.seenPolicy || 'everyone', readReceipts: member.readReceipts !== false, ...chatPrefsOf(member), teams: teamList(member.teams) }
}

const PM_POLICIES = ['request', 'everyone', 'nobody'] as const
/** Ask first (a request, the default) · anyone (the chat opens at once) · nobody (no new private chats; current ones stay). */
export async function pmPolicy(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const policy = PM_POLICIES.find((p) => p === b.policy)
  if (!policy) throw new ChatError(ctx.t('chat.err.notAllowed'))
  await ctx.payload.update({ collection: 'members', id: ctx.viewer.uid, data: { pmPolicy: policy }, overrideAccess: true })
  return { policy }
}
