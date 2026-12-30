import { chatConfig, isObjectId } from './data'
import { cleanGif } from './gifs'
import { groupIdOf, roomVisibility } from './groups'
import { mediaPolicy, roomMedia } from './media-policy'
import { findPair } from './pm'
import { ChatError, createMessage, prepareSend, type Ctx } from './service'

/*
 * A place, a person or a GIF, sent as a message.
 *  - `loc`: where the author was at that moment (never live). Only where nobody but the people of the chat reads along: a
 *    private chat, or a group people must join to read.
 *  - `contact`: someone on TalkBie (their id), never a phone number: the rules refuse those. Only myself or someone I chat with,
 *    so ids can't be tried out.
 *  - `gif`: a GIF of KLIPY, by its address there (src/chat/gifs.ts). Wherever I may send photos.
 *  - `text` is made here, for older apps: the place's name and a map link; the person's name and @username; "GIF".
 *  - Both are kept encrypted (`card`), like the text. In an end-to-end encrypted chat they are inside the sealed message and
 *    the server doesn't know them (src/chat/e2ee.ts).
 */
export const PLACE_NAME_MAX = 100
type Body = Record<string, unknown>
const num = (v: unknown, max: number) => (typeof v === 'number' && Number.isFinite(v) && Math.abs(v) <= max ? v : null)
/** about a metre: nothing finer is worth keeping */
const round = (v: number) => Math.round(v * 1e5) / 1e5

/** `send` with `loc` {lat, lng, acc?, name?}, `contact` {uid} or `gif` {url, w, h, title?}. */
export async function sendCard(ctx: Ctx, b: Body) {
  if (b.gif) return sendGif(ctx, b)
  return b.loc ? sendPlace(ctx, b, b.loc as Body) : sendContact(ctx, b, (b.contact && typeof b.contact === 'object' ? b.contact : {}) as Body)
}

/** private chats and groups; not the lounge, the match rooms or the help chat */
function needChat(ctx: Ctx, room: string) {
  if (!room.startsWith('pm:') && !groupIdOf(room)) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
}

async function sendPlace(ctx: Ctx, b: Body, v: Body) {
  const la = num(v.lat, 90), ln = num(v.lng, 180), acc = num(v.acc, 100_000)
  if (la === null || ln === null) throw new ChatError(ctx.t('place.err.bad'))
  const name = (typeof v.name === 'string' ? v.name : '').trim().replace(/\s+/g, ' ')
  if (name.length > PLACE_NAME_MAX) throw new ChatError(ctx.t('chat.err.tooLong', { n: PLACE_NAME_MAX }))
  const p = await prepareSend(ctx, b, '', { also: name ? [name] : [] })
  needChat(ctx, p.room)
  if (!(await onlyTheirs(ctx, p.room))) throw new ChatError(ctx.t('place.err.notHere'), 403)
  const lat = round(la), lng = round(ln)
  const loc = { lat, lng, ...(acc !== null && acc >= 0 ? { acc: Math.round(acc) } : {}), ...(name ? { name } : {}) }
  return createMessage(ctx, b, p, (name ? name + '\n' : '') + `https://maps.google.com/?q=${lat},${lng}`, undefined, undefined, { card: { loc } })
}

/** only the people of this chat can read it */
async function onlyTheirs(ctx: Ctx, room: string) {
  if (room.startsWith('pm:')) return true
  const gid = groupIdOf(room)
  if (!gid) return false
  const r = await ctx.payload.findByID({ collection: 'chat-rooms', id: gid, depth: 0, overrideAccess: true, disableErrors: true })
  return !!r && !roomVisibility(r).preview
}

async function sendContact(ctx: Ctx, b: Body, v: Body) {
  const me = ctx.viewer.uid as string, uid = isObjectId(v.uid) ? v.uid : null
  const p = await prepareSend(ctx, b, '')
  needChat(ctx, p.room)
  const known = !!uid && (ctx.viewer.kind === 'staff' || uid === me || (await findPair(ctx.payload, me, uid))?.status === 'accepted')
  const m = known ? await ctx.payload.findByID({ collection: 'members', id: uid, depth: 0, overrideAccess: true, disableErrors: true }) : null
  if (!m || m.status === 'banned') throw new ChatError(ctx.t('contact.err.gone'), 404)
  return createMessage(ctx, b, p, m.displayName + (m.username ? ` (@${m.username})` : ''), undefined, undefined, { card: { contact: { uid: String(m.id) } } })
}

export const GIF_TEXT = 'GIF'
async function sendGif(ctx: Ctx, b: Body) {
  const gif = cleanGif(b.gif)
  if (!gif) throw new ChatError(ctx.t('gif.err.bad'))
  const p = await prepareSend(ctx, b, '')
  await needPictures(ctx, p.room)
  return createMessage(ctx, b, p, GIF_TEXT, undefined, undefined, { card: { gif } })
}

/** may I send a picture there? (the same rules as for a photo) */
export async function needPictures(ctx: Ctx, room: string) {
  if (ctx.viewer.kind !== 'staff' && room !== 'dm:' + ctx.viewer.uid) {
    const pm = room.startsWith('pm:')
    if (!(pm ? (await chatConfig(ctx.payload)).pmPictures : ctx.perms.sendPictures)) throw new ChatError(ctx.t(pm ? 'chat.err.pmPicturesOff' : 'chat.err.imagesDmOnly'), 403)
  }
  if (roomMedia(await mediaPolicy(ctx.payload), room)?.view === 'none') throw new ChatError(ctx.t('chat.err.mediaOff'), 403)
}
