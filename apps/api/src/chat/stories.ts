/*
 * Stories: a photo, a short video (≤ 60 s) or a line of text on colours, for 6, 12, 24 or 48 hours.
 * Who sees one: its author's contacts (accepted private chat, the default), contacts except some, everyone signed in, or
 * chosen people; never someone the author blocked or hides their stories from (`story-hide`). The feed (`stories`)
 * shows mine, my contacts' and those I was chosen for; muted authors (`story-mute`) come last, marked `muted`. Anyone's
 * visible ones open from their profile (`stories-of`). Viewing is recorded (`story-view`, with an optional reaction:
 * the author gets a notification); the author sees who (`story-viewers`). An answer goes to the author's private
 * chat, quoting the story (`story-reply`). When a story ends, it, its file and its views go (clean-up every 15 minutes).
 *
 * End-to-end encrypted stories (`sealed`, for any audience but "everyone"): the phone encrypts the photo / video (and
 * the small picture of a video) with a random story key, and the text / caption / colours into `cipher`; the server
 * keeps opaque files (`story-files`, with their SHA-256) and hands the story key to nobody: the author's phone sends it
 * to each viewer as an `inbox-send` box of kind `story` (allowed for that story's audience only, contacts or not).
 *
 * New stories: the audience hears it live (`stories` event), through sync (stream s:<author>; u:<uid> for chosen people
 * who aren't contacts) and with a silent push that wakes the app to sync. An ended story is logged too (sync drops it).
 */
import { oneEmoji } from './emoji'
import { randomBytes } from 'crypto'
import sharp from 'sharp'
import type { Payload } from 'payload'
import type { Story } from '../payload-types'
import { isGradient } from '@oddsclub/shared/gradient'
import { broadcast, toUid } from './hub'
import { holdLock } from './cluster'
import { logChange } from './sync'
import { findPair, relationsOf } from './pm'
import { chatConfig, isObjectId, profilesFor } from './data'
import { ChatError, checkText, createMessage, needPoster, prepareSend, type Ctx } from './service'
import { checkSum, dropUnusedFiles } from './e2ee'
import { pushSignal, pushToMember } from './push'

type Body = Record<string, unknown>
const str = (v: unknown, max = 200) => (typeof v === 'string' ? v.slice(0, max) : '')
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

const HOURS = [6, 12, 24, 48]
const ACTIVE_MAX = 30                  // stories a member can have running
const PHOTO_MAX = 10 * 1024 * 1024
const VIDEO_MAX = 50 * 1024 * 1024
const VIDEO_SECONDS = 60
const VIDEO_TYPES: Record<string, string> = { 'video/mp4': 'mp4', 'video/quicktime': 'mov', 'video/webm': 'webm' }
const PHOTO_TYPES = ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif']
const PEOPLE_MAX = 200
const SEALED_MARGIN = 1024 * 1024        // encryption adds a little to each file
const SEALED_THUMB_MAX = 512 * 1024
const CIPHER_MAX = 16 * 1024             // the sealed text / caption (base64)
const LIST_MAX = 1000                    // muted / hidden people kept per member
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const raw = (payload: Payload, slug: string): any => (payload.db as any).collections[slug]

function needMember(ctx: Ctx) {
  if (ctx.viewer.kind !== 'member' || !ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  return ctx.viewer.uid
}

/** My contacts (accepted private chats) and the people I blocked / who blocked me (they never see each other's stories). */
async function circle(payload: Payload, uid: string) {
  const rels = await relationsOf(payload, uid)
  const contacts = new Set(rels.filter((r) => r.status === 'accepted').map((r) => r.uid))
  const res = await payload.find({ collection: 'chat-requests', where: { and: [{ status: { equals: 'blocked' } }, { or: [{ from: { equals: uid } }, { to: { equals: uid } }] }] }, pagination: false, depth: 0, overrideAccess: true })
  const blocked = new Set(res.docs.map((d) => (relId(d.from) === uid ? relId(d.to) : relId(d.from))))
  return { contacts, blocked }
}

const idList = (v: unknown) => (Array.isArray(v) ? v.map(String).filter(isObjectId) : [])

/** The people each of these authors hides their stories from. */
async function hiddenBy(payload: Payload, authors: string[]) {
  const out = new Map<string, Set<string>>()
  const ids = [...new Set(authors)].filter(isObjectId)
  if (!ids.length) return out
  const res = await payload.find({ collection: 'members', where: { id: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { storyHidden: true } })
  for (const m of res.docs) out.set(String(m.id), new Set(idList(m.storyHidden)))
  return out
}

type Circle = { contacts: Set<string>; blocked: Set<string>; hidden?: Map<string, Set<string>> }
/** May `viewer` see this story? (c: the viewer's circle, with the authors' hidden lists when known) */
function canSee(s: Story, viewer: string | null, staff: boolean, c: Circle | null) {
  const author = relId(s.author)
  if (s.removed || Date.parse(s.expiresAt) <= Date.now()) return false
  if (staff || author === viewer) return true
  if (!viewer || !c || c.blocked.has(author)) return false
  if (c.hidden?.get(author)?.has(viewer)) return false
  const people = idList(s.people)
  if (s.audience === 'everyone') return true
  if (s.audience === 'selected') return people.includes(viewer)
  if (s.audience === 'except') return c.contacts.has(author) && !people.includes(viewer)
  return c.contacts.has(author)
}

/** For the encryption keys (src/chat/e2ee.ts): is `other` in the audience of my sealed story `storyId` (or am I in
 *  theirs)? Lets the author send the story key to a chosen viewer who isn't a contact. */
export async function storyReach(payload: Payload, me: string, other: string, storyId: string) {
  if (!isObjectId(storyId)) return false
  const s = (await payload.findByID({ collection: 'stories', id: storyId, depth: 0, overrideAccess: true, disableErrors: true })) as Story | null
  if (!s || !s.sealed) return false
  const author = relId(s.author)
  if (author !== me && author !== other) return false
  const viewer = author === me ? other : me
  const c: Circle = { ...(await circle(payload, viewer)), hidden: await hiddenBy(payload, [author]) }
  return canSee(s, viewer, false, c)
}

type Media = { url?: string | null } | string | null | undefined
const urlOf = (m: Media) => (m && typeof m === 'object' ? m.url || null : null)
type SealedFile = { url?: string | null; filesize?: number | null; sha256?: string | null } | string | null | undefined
const fileOf = (f: SealedFile) => (f && typeof f === 'object' && f.url ? { url: f.url, size: f.filesize || null, sha256: f.sha256 || null } : null)
function view(s: Story, seen: Map<string, string | null>, mine: boolean, muted = false) {
  const sealed = !!s.sealed
  return {
    id: String(s.id), kind: s.kind,
    ...(sealed
      ? { sealed: true, cipher: s.cipher ?? null, file: fileOf(s.file as SealedFile), thumbFile: fileOf(s.thumbFile as SealedFile), overlayFile: fileOf(s.overlayFile as SealedFile), url: null, thumb: null, text: '', gradient: null, font: null, overlay: null }
      : { url: urlOf(s.media as Media), thumb: urlOf(s.thumb as Media), text: s.text || '', gradient: s.gradient || null, font: s.font || null, overlay: urlOf(s.overlay as Media) }),
    duration: s.duration || null, at: Date.parse(s.createdAt), expiresAt: Date.parse(s.expiresAt), replies: s.replies !== false,
    seen: seen.has(String(s.id)), reaction: seen.get(String(s.id)) || null,
    ...(mine ? { audience: s.audience, views: s.views || 0, ...(s.audience === 'selected' || s.audience === 'except' ? { people: idList(s.people) } : {}) } : {}),
    ...(muted ? { muted: true } : {}),
  }
}

async function seenBy(payload: Payload, uid: string, ids: string[]) {
  const out = new Map<string, string | null>()
  if (!ids.length) return out
  const res = await payload.find({ collection: 'story-views', where: { and: [{ viewer: { equals: uid } }, { story: { in: ids } }] }, pagination: false, depth: 0, overrideAccess: true })
  for (const v of res.docs) out.set(relId(v.story), v.reaction || null)
  return out
}

async function liveStories(payload: Payload, authors: string[]) {
  if (!authors.length) return []
  const res = await payload.find({ collection: 'stories', where: { and: [{ author: { in: authors } }, { removed: { not_equals: true } }, { expiresAt: { greater_than: new Date().toISOString() } }] }, sort: 'createdAt', pagination: false, depth: 1, overrideAccess: true })
  return res.docs as Story[]
}

function grouped(list: Story[], me: string, seen: Map<string, string | null>, muted: Set<string>) {
  const by = new Map<string, ReturnType<typeof view>[]>()
  for (const s of list) { const a = relId(s.author); by.set(a, [...(by.get(a) || []), view(s, seen, a === me)]) }
  // mine first, then authors with something unseen, newest first; muted authors last
  return [...by.entries()]
    .map(([uid, items]) => ({ uid, items, unseen: items.some((i) => !i.seen), last: items[items.length - 1].at, ...(muted.has(uid) ? { muted: true } : {}) }))
    .sort((a, b) => (a.uid === me ? -1 : b.uid === me ? 1 : Number(!!a.muted) - Number(!!b.muted) || Number(b.unseen) - Number(a.unseen) || b.last - a.last))
}

async function mySettings(payload: Payload, me: string) {
  const m = await payload.findByID({ collection: 'members', id: me, depth: 0, overrideAccess: true, disableErrors: true, select: { storyMuted: true, storyHidden: true } })
  return { muted: idList(m?.storyMuted), hidden: idList(m?.storyHidden) }
}

/** authors who chose me for a story running now (not contacts, or contacts all the same) */
async function chosenFor(payload: Payload, me: string) {
  const rows = await raw(payload, 'stories').find({ audience: 'selected', people: me, removed: { $ne: true }, expiresAt: { $gt: new Date() } }, { author: 1 }).lean()
  return [...new Set((rows as { author: unknown }[]).map((r) => String(r.author)))]
}

/** The feed: my stories and my contacts' (only those I may see). */
export async function stories(ctx: Ctx) {
  const me = needMember(ctx)
  const c: Circle = await circle(ctx.payload, me)
  const authors = [...new Set([me, ...c.contacts, ...(await chosenFor(ctx.payload, me))])]
  c.hidden = await hiddenBy(ctx.payload, authors)
  const list = (await liveStories(ctx.payload, authors)).filter((s) => canSee(s, me, false, c))
  const seen = await seenBy(ctx.payload, me, list.map((s) => String(s.id)))
  const feed = grouped(list, me, seen, new Set((await mySettings(ctx.payload, me)).muted))
  return { feed, profiles: await profilesFor(ctx.payload, feed.map((f) => f.uid)) }
}

/** One member's stories that I may see (from their profile). */
export async function storiesOf(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const uid = str(b.uid, 40)
  if (!isObjectId(uid)) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const c: Circle = { ...(await circle(ctx.payload, me)), hidden: await hiddenBy(ctx.payload, [uid]) }
  const list = (await liveStories(ctx.payload, [uid])).filter((s) => canSee(s, me, false, c))
  const seen = await seenBy(ctx.payload, me, list.map((s) => String(s.id)))
  const muted = (await mySettings(ctx.payload, me)).muted.includes(uid)
  return { items: list.map((s) => view(s, seen, uid === me, muted)), profiles: await profilesFor(ctx.payload, [uid]) }
}

/**
 * Post a story (multipart: kind, file, thumb (videos), text, gradient (text stories), duration, audience, people, hours,
 * replies). Sealed (`sealed=true`, audience not "everyone"): file and thumb are encrypted bytes (+ `sha256`, `thumbSha256`
 * optional, checked), text / gradient are inside `cipher` (JSON { v: 1, b: base64 }), nothing is re-encoded.
 */
export async function storyPost(ctx: Ctx, form: FormData) {
  needPoster(ctx)
  const me = needMember(ctx)
  const p = ctx.payload
  const b: Body = Object.fromEntries([...form.entries()].filter(([, v]) => typeof v === 'string'))
  const kind = b.kind === 'video' || b.kind === 'text' ? b.kind : 'photo'
  const sealed = b.sealed === 'true' || b.sealed === true
  const text = sealed ? '' : str(b.text, 701).trim()
  if (text.length > 700) throw new ChatError(ctx.t('stories.err.text'))
  if (text) { const bad = checkText(ctx, await chatConfig(p), text); if (bad) throw new ChatError(bad) }
  const running = await p.count({ collection: 'stories', where: { and: [{ author: { equals: me } }, { removed: { not_equals: true } }, { expiresAt: { greater_than: new Date().toISOString() } }] }, overrideAccess: true })
  if (running.totalDocs >= ACTIVE_MAX) throw new ChatError(ctx.t('stories.err.max', { n: ACTIVE_MAX }), 429)
  const audience = b.audience === 'everyone' || b.audience === 'selected' || b.audience === 'except' ? b.audience : 'contacts'
  if (sealed && audience === 'everyone') throw new ChatError(ctx.t('stories.err.sealedEveryone'))
  let people: string[] | undefined
  if (audience === 'selected' || audience === 'except') {
    try { const a = JSON.parse(str(b.people, 20000) || '[]'); people = Array.isArray(a) ? [...new Set(a.map(String).filter(isObjectId))].filter((u) => u !== me).slice(0, PEOPLE_MAX) : [] } catch { people = [] }
    if (audience === 'selected' && !people.length) throw new ChatError(ctx.t('stories.err.people'))
  }
  let cipher: { v: 1; b: string } | undefined
  if (sealed) {
    let c: unknown = b.cipher
    try { if (typeof c === 'string') c = JSON.parse(c) } catch { c = null }
    const cb = c && typeof c === 'object' ? (c as Body).b : null
    if (typeof cb !== 'string' || !cb || cb.length > CIPHER_MAX || !/^[A-Za-z0-9+/_-]+={0,2}$/.test(cb) || (c as Body).v !== 1) throw new ChatError(ctx.t('e2ee.err.cipher'))
    cipher = { v: 1, b: cb }
  }
  const hours = HOURS.includes(Number(b.hours)) ? Number(b.hours) : 24
  let media: string | undefined, thumb: string | undefined, file: string | undefined, thumbFile: string | undefined, overlayFile: string | undefined, overlay: string | undefined, duration: number | undefined
  const store = async (data: Buffer, mimetype: string, ext: string) => String((await p.create({ collection: 'story-media', overrideAccess: true, data: { owner: me }, file: { data, mimetype, name: `s-${randomBytes(12).toString('hex')}.${ext}`, size: data.length } })).id)
  /** an encrypted file, checked against its SHA-256 when the phone gives one */
  const storeSealed = async (f: FormDataEntryValue | null, max: number, claimed: unknown) => {
    if (!(f instanceof File) || !f.size) throw new ChatError(ctx.t('stories.err.file'))
    if (f.size > max) throw new ChatError(ctx.t(kind === 'video' ? 'stories.err.videoBig' : 'stories.err.file'))
    const data = Buffer.from(await f.arrayBuffer())
    const sha256 = checkSum(data, claimed)
    if (!sha256) throw new ChatError(ctx.t('chat.err.checksum'))
    return String((await p.create({ collection: 'story-files', overrideAccess: true, data: { owner: me, sha256 }, file: { data, mimetype: 'application/octet-stream', name: `s-${randomBytes(12).toString('hex')}.bin`, size: data.length } })).id)
  }
  const photo = async (f: FormDataEntryValue | null) => {
    if (!(f instanceof File) || !f.size) throw new ChatError(ctx.t('stories.err.file'))
    if (f.size > PHOTO_MAX || (f.type && !PHOTO_TYPES.includes(f.type))) throw new ChatError(ctx.t('stories.err.file'))
    try {
      // re-encoded (strips location and other metadata), at most 1440 × 2560 (webp keeps the transparency of an overlay)
      const data = await sharp(Buffer.from(await f.arrayBuffer()), { limitInputPixels: 60_000_000 }).rotate().resize(1440, 2560, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 82 }).toBuffer()
      return store(data, 'image/webp', 'webp')
    } catch { throw new ChatError(ctx.t('stories.err.file')) }
  }
  if (kind === 'video') {
    duration = Math.max(0, Math.min(600, Number(b.duration) || 0))
    if (!duration || duration > VIDEO_SECONDS + 1) throw new ChatError(ctx.t('stories.err.videoLong', { s: VIDEO_SECONDS }))
  }
  if (sealed) {
    if (kind === 'photo') file = await storeSealed(form.get('file'), PHOTO_MAX + SEALED_MARGIN, b.sha256)
    else if (kind === 'video') {
      file = await storeSealed(form.get('file'), VIDEO_MAX + SEALED_MARGIN, b.sha256)
      if (form.get('thumb') instanceof File) thumbFile = await storeSealed(form.get('thumb'), SEALED_THUMB_MAX, b.thumbSha256)
      if (form.get('overlay') instanceof File) overlayFile = await storeSealed(form.get('overlay'), PHOTO_MAX + SEALED_MARGIN, b.overlaySha256)
    }
  } else if (kind === 'photo') media = await photo(form.get('file'))
  else if (kind === 'video') {
    const f = form.get('file')
    const type = f instanceof File ? String(f.type || '').split(';')[0].trim().toLowerCase() : ''
    if (!(f instanceof File) || !f.size || !VIDEO_TYPES[type]) throw new ChatError(ctx.t('stories.err.file'))
    if (f.size > VIDEO_MAX) throw new ChatError(ctx.t('stories.err.videoBig'))
    media = await store(Buffer.from(await f.arrayBuffer()), type, VIDEO_TYPES[type])   // (the phone compresses it before)
    if (form.get('thumb') instanceof File) thumb = await photo(form.get('thumb'))
    if (form.get('overlay') instanceof File) overlay = await photo(form.get('overlay'))
  } else if (!text) throw new ChatError(ctx.t('stories.err.text'))
  const story = await p.create({
    collection: 'stories', overrideAccess: true,
    data: {
      author: me, kind, media, thumb, file, thumbFile, overlayFile, sealed, cipher, text: text || undefined, duration,
      gradient: !sealed && kind === 'text' && isGradient(b.gradient) ? b.gradient : undefined,
      font: !sealed && kind === 'text' && (b.font === 'sans' || b.font === 'condensed' || b.font === 'plex') ? b.font : undefined,
      overlay,
      audience, people, replies: !(b.replies === 'false' || b.replies === false), views: 0,
      expiresAt: new Date(Date.now() + hours * 3600e3).toISOString(),
    },
  })
  const viewers = await audienceOf(p, me, audience, people)
  announce(me, viewers)
  await logChange(p, 's:' + me, 'stories', String(story.id))
  // chosen people who aren't contacts don't follow s:<me>: their own stream
  const { contacts } = await circle(p, me)
  for (const u of viewers) if (!contacts.has(u)) await logChange(p, 'u:' + u, 'stories', String(story.id))
  pushSignal(p, viewers, { kind: 'stories', uid: me })
  return { id: String(story.id), expiresAt: Date.now() + hours * 3600e3, viewers: sealed ? viewers : undefined }
}

/** Who may see a new story (the author's phone sends the key of a sealed one to each of them). */
async function audienceOf(payload: Payload, author: string, audience: string, people?: string[]) {
  const { contacts, blocked } = await circle(payload, author)
  const hidden = (await hiddenBy(payload, [author])).get(author) || new Set<string>()
  const list = audience === 'selected' ? (people || []) : audience === 'except' ? [...contacts].filter((u) => !(people || []).includes(u)) : [...contacts]
  return [...new Set(list)].filter((u) => u !== author && !blocked.has(u) && !hidden.has(u))
}

/** Tell the people who may see it (live): their feed has something new. */
function announce(author: string, viewers: string[]) {
  broadcast({ type: 'stories', uid: author }, { uids: [...new Set([...viewers, author])] })
}

async function loadStory(ctx: Ctx, id: unknown) {
  const sid = str(id, 40)
  const s = isObjectId(sid) ? ((await ctx.payload.findByID({ collection: 'stories', id: sid, depth: 1, overrideAccess: true, disableErrors: true })) as Story | null) : null
  if (!s) throw new ChatError(ctx.t('stories.err.gone'), 404)
  return s
}

/** I watched it (and maybe reacted: an emoji). */
export async function storyView(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const s = await loadStory(ctx, b.id)
  const author = relId(s.author)
  if (!canSee(s, me, false, { ...(await circle(ctx.payload, me)), hidden: await hiddenBy(ctx.payload, [author]) })) throw new ChatError(ctx.t('stories.err.gone'), 404)
  if (author === me) return {}
  const reaction = typeof b.reaction === 'string' ? oneEmoji(b.reaction) ?? '' : undefined
  const had = await ctx.payload.find({ collection: 'story-views', where: { and: [{ story: { equals: s.id } }, { viewer: { equals: me } }] }, limit: 1, depth: 0, overrideAccess: true })
  if (had.docs[0]) {
    if (reaction !== undefined && reaction !== had.docs[0].reaction) await ctx.payload.update({ collection: 'story-views', id: had.docs[0].id, overrideAccess: true, data: { reaction: reaction || null } })
  } else {
    await ctx.payload.create({ collection: 'story-views', overrideAccess: true, data: { story: s.id, viewer: me, reaction: reaction || undefined } })
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    await ((ctx.payload.db as any).collections.stories).updateOne({ _id: s.id }, { $inc: { views: 1 } })
  }
  if (reaction && reaction !== had.docs[0]?.reaction) {
    broadcast({ type: 'storyView', id: String(s.id), uid: me, reaction }, toUid(author))
    reactionNote(ctx, author, String(s.id), reaction).catch(() => {})
  }
  return {}
}

/** A notification to the author: "<name> reacted 🔥 to your story" (in the author's language). */
async function reactionNote(ctx: Ctx, author: string, story: string, reaction: string) {
  const name = (ctx.member?.displayName || '').slice(0, 40)
  await pushToMember(ctx.payload, author, {
    title: name, body: `${name} ${reaction}`, tag: 'story-' + story,
    i18n: { key: 'stories.push.reacted', vars: { name, reaction } },
    data: { kind: 'storyReaction', story, uid: ctx.viewer.uid || '' },
  })
}

/** The author: who saw it, and their reactions. */
export async function storyViewers(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const s = await loadStory(ctx, b.id)
  if (relId(s.author) !== me) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const res = await ctx.payload.find({ collection: 'story-views', where: { story: { equals: s.id } }, sort: '-createdAt', limit: 500, depth: 0, overrideAccess: true })
  const viewers = res.docs.map((v) => ({ uid: relId(v.viewer), at: Date.parse(v.createdAt), reaction: v.reaction || null }))
  return { viewers, total: s.views || viewers.length, profiles: await profilesFor(ctx.payload, viewers.map((v) => v.uid)) }
}

/** Answer a story: a message in the author's private chat, quoting it. */
export async function storyReply(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const s = await loadStory(ctx, b.id)
  const author = relId(s.author)
  if (author === me || !canSee(s, me, false, { ...(await circle(ctx.payload, me)), hidden: await hiddenBy(ctx.payload, [author]) })) throw new ChatError(ctx.t('stories.err.gone'), 404)
  if (s.replies === false) throw new ChatError(ctx.t('stories.err.noReplies'), 403)
  const pair = await findPair(ctx.payload, me, author)
  if (!pair || pair.status !== 'accepted') throw new ChatError(ctx.t('stories.err.noChat'), 403)
  const text = str(b.text, 5000).trim()
  if (!text) throw new ChatError(ctx.t('chat.sendFailed'))
  const p = await prepareSend(ctx, { ...b, pmTo: author, room: undefined, reply: undefined }, text)
  // (a sealed story: no picture in the quote, the server can't make one; the phones show it from their own copy)
  const pic = s.sealed ? null : urlOf(s.thumb as Media) || (s.kind === 'photo' ? urlOf(s.media as Media) : null)
  return createMessage(ctx, b, p, text, undefined, undefined, { story: { id: String(s.id), kind: s.kind, ...(s.sealed ? { sealed: true } : {}), ...(pic ? { thumb: pic } : {}) } })
}

/** My story settings: the authors I muted, the people I hide my stories from. */
export async function storySettings(ctx: Ctx) {
  const me = needMember(ctx)
  const st = await mySettings(ctx.payload, me)
  return { ...st, profiles: await profilesFor(ctx.payload, [...st.muted, ...st.hidden]) }
}

/** Mute / unmute someone's stories {uid, on}: they stay in my feed, last, without the "new" ring. */
export async function storyMute(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const uid = str(b.uid, 40)
  if (!isObjectId(uid) || uid === me) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const st = await mySettings(ctx.payload, me)
  const muted = b.on === false || b.on === 'false' ? st.muted.filter((u) => u !== uid) : [...new Set([uid, ...st.muted])].slice(0, LIST_MAX)
  await ctx.payload.update({ collection: 'members', id: me, overrideAccess: true, data: { storyMuted: muted } })   // (logged for my other devices by the members hook)
  return { muted }
}

/**
 * Hide my stories from people: {uids: [...]} replaces the list, or {uid, on} adds / removes one. Those added stop
 * seeing my running stories at once (their feed refreshes); those removed see them again.
 */
export async function storyHide(ctx: Ctx, b: Body) {
  const me = needMember(ctx)
  const st = await mySettings(ctx.payload, me)
  let hidden: string[]
  if (Array.isArray(b.uids)) hidden = [...new Set(b.uids.map((u) => str(u, 40)).filter(isObjectId))].filter((u) => u !== me)
  else {
    const uid = str(b.uid, 40)
    if (!isObjectId(uid) || uid === me) throw new ChatError(ctx.t('chat.err.notAllowed'))
    hidden = b.on === false || b.on === 'false' ? st.hidden.filter((u) => u !== uid) : [uid, ...st.hidden]
  }
  if (hidden.length > LIST_MAX) throw new ChatError(ctx.t('stories.err.tooMany', { n: LIST_MAX }))
  await ctx.payload.update({ collection: 'members', id: me, overrideAccess: true, data: { storyHidden: hidden } })
  const was = new Set(st.hidden), now = new Set(hidden)
  const changed = [...hidden.filter((u) => !was.has(u)), ...st.hidden.filter((u) => !now.has(u))]
  if (changed.length) {
    broadcast({ type: 'stories', uid: me }, { uids: changed })
    for (const u of changed.slice(0, 200)) await logChange(ctx.payload, 'u:' + u, 'stories', me)
  }
  return { hidden }
}

/** Take it down (the author, or the team). */
export async function storyDelete(ctx: Ctx, b: Body) {
  const s = await loadStory(ctx, b.id)
  const author = relId(s.author)
  if (ctx.viewer.kind !== 'staff' && author !== ctx.viewer.uid) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  await forgetStory(ctx.payload, s)
  await logChange(ctx.payload, 's:' + author, 'stories', String(s.id))
  broadcast({ type: 'stories', uid: author }, toUid(author))
  return {}
}

export async function forgetStory(payload: Payload, s: Story) {
  for (const m of [s.media, s.thumb]) { const id = relId(m); if (id) await payload.delete({ collection: 'story-media', id, overrideAccess: true }).catch(() => {}) }
  for (const m of [s.file, s.thumbFile, s.overlayFile]) { const id = relId(m); if (id) await payload.delete({ collection: 'story-files', id, overrideAccess: true }).catch(() => {}) }
  await payload.delete({ collection: 'story-views', where: { story: { equals: s.id } }, overrideAccess: true })
  await payload.delete({ collection: 'stories', id: s.id, overrideAccess: true })
}

/** Ended stories (and their files and views) go; encrypted uploads never sent go. Every 15 minutes, one process. */
export async function storiesCleanup(payload: Payload) {
  let n = 0
  for (;;) {
    const old = await payload.find({ collection: 'stories', where: { or: [{ expiresAt: { less_than: new Date().toISOString() } }, { removed: { equals: true } }] }, limit: 100, depth: 0, overrideAccess: true })
    for (const s of old.docs) {
      await forgetStory(payload, s as Story); n++
      await logChange(payload, 's:' + relId(s.author), 'stories', String(s.id))   // (its viewers' sync drops it)
    }
    if (old.docs.length < 100) break
  }
  await dropUnusedFiles(payload)
  return n
}
const g = globalThis as unknown as { __ocStoriesTimer?: ReturnType<typeof setInterval> }
export function scheduleStoriesCleanup(payload: Payload) {
  if (g.__ocStoriesTimer) return
  const tick = () => { holdLock('stories', 14 * 60e3).then(async (mine) => { if (mine) await storiesCleanup(payload) }).catch((e) => payload.logger.error({ err: e, msg: '[stories] clean-up failed' })) }
  g.__ocStoriesTimer = setInterval(tick, 15 * 60e3)
  g.__ocStoriesTimer.unref?.()
  setTimeout(tick, 90e3)
}
