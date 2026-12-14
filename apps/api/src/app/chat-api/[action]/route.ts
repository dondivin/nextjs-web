import { getPayload } from 'payload'
import { generateExpiredPayloadCookie, generatePayloadCookie } from 'payload/shared'
import config from '@payload-config'
import * as chat from '@/chat/service'
import { ACTIONS, AUTH_SESSION_ACTIONS } from '@/chat/actions'
import { afterPasswordSignIn } from '@/chat/auth'
import { uploadSealedFile } from '@/chat/e2ee'
import { storyPost } from '@/chat/stories'
import { backupPut } from '@/chat/backup'
import { sendDoc, sendVideo } from '@/chat/attachments'
import { runOnce } from '@/chat/sync'

export const dynamic = 'force-dynamic'
export const runtime = 'nodejs'

/**
 * POST /chat-api/<action> with a JSON body. Answers { ok: true, ... } or { error: "<message in the visitor's language>" }.
 * Only JSON is accepted, so other sites can't post here with a plain HTML form (the session cookie is SameSite=Lax as well).
 */
export async function POST(req: Request, { params }: { params: Promise<{ action: string }> }) {
  const { action } = await params
  // multipart uploads (profile photo, chat picture). Same-origin only (cross-site requests don't carry the Lax session cookie anyway).
  if (UPLOADS.has(action)) {
    const origin = req.headers.get('origin')
    if (origin && !sameSite(origin, req)) return json({ error: 'Forbidden' }, 403)
    const payload = await getPayload({ config })
    const ctx = await chat.context(payload, req.headers, String(req.headers.get('x-oc-locale') || 'en'))
    try {
      const form = await req.formData()
      // (an upload sent again with the same opId is not stored twice: src/chat/sync.ts runOnce)
      const opId = form.get('opId')
      if (action === 'image') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => chat.sendImage(ctx, form))) })
      if (action === 'voice') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => chat.sendVoice(ctx, form))) })
      if (action === 'video') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => sendVideo(ctx, form))) })
      if (action === 'doc') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => sendDoc(ctx, form))) })
      if (action === 'sticker') return json({ ok: true, ...(await chat.addSticker(ctx, form)) })
      if (action === 'room-photo') return json({ ok: true, ...(await chat.roomPhoto(ctx, form)) })
      if (action === 'file') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => uploadSealedFile(ctx, form))) })
      if (action === 'story-post') return json({ ok: true, ...(await runOnce(ctx, action, opId, () => storyPost(ctx, form))) })
      if (action === 'backup-put') return json({ ok: true, ...(await backupPut(ctx, form)) })
      const file = form.get('file')
      return json({ ok: true, ...(await chat.uploadAvatar(ctx, file instanceof File ? file : null)) })
    } catch (e) {
      if (e instanceof chat.ChatError) return json({ error: e.message }, e.status)
      payload.logger.error({ err: e, msg: '[chat] ' + action + ' upload failed' })
      return json({ error: ctx.t(action === 'voice' ? 'chat.err.voiceType' : action === 'avatar' || action === 'image' || action === 'sticker' || action === 'room-photo' ? 'auth.err.photoType' : 'auth.err.generic') }, 400)   // (an audio file isn't "a photo")
    }
  }
  if (!(req.headers.get('content-type') || '').includes('application/json')) return json({ error: 'Unsupported content type' }, 415)
  let body: Record<string, unknown> = {}
  try {
    body = (await req.json()) || {}
  } catch {
    return json({ error: 'Bad request' }, 400)
  }
  const payload = await getPayload({ config })
  const ctx = await chat.context(payload, req.headers, String(req.headers.get('x-oc-locale') || 'en'))
  try {
    if (action === 'signup' || action === 'login' || action === 'reset') {
      const r = action === 'signup' ? await chat.signUp(ctx, body) : action === 'reset' ? await chat.resetPassword(ctx, body) : await chat.logIn(ctx, body)
      await afterPasswordSignIn(ctx, r.token as string, !isApp(req))   // this sign-in is the account's one device
      // the mobile app (header x-oc-client: app) gets the token itself: it sends it back as "Authorization: JWT <token>"
      // (a native app can't use the cookie). The website only gets the cookie, so its pages never see the token.
      return json({ ok: true, name: r.name, ...(isApp(req) ? { token: r.token, exp: r.exp } : {}) }, 200, sessionCookie(payload, r.token as string))
    }
    // sign-in by code: a step that ends signed in answers like `login` (cookie for the website, token for the app)
    const step = AUTH_SESSION_ACTIONS[action]
    if (step) {
      const r = await step(ctx, body)
      if (!r.token) return json({ ok: true, ...r })
      const { token, exp, ...rest } = r
      return json({ ok: true, ...rest, ...(isApp(req) ? { token, exp } : {}) }, 200, sessionCookie(payload, token as string))
    }
    if (action === 'refresh') return json({ ok: true, ...(await chat.refreshToken(ctx)) })
    if (action === 'logout') {
      await chat.endSession(ctx)
      return json({ ok: true }, 200, expiredCookie(payload))
    }
    const fn = ACTIONS[action]
    if (!fn) return json({ error: 'Not found' }, 404)
    // `opId` (any action): run once per account; a retry gets the first answer back
    return json({ ok: true, ...(await runOnce(ctx, action, body.opId, () => fn(ctx, body))) })
  } catch (e) {
    if (e instanceof chat.ChatError) return json({ error: e.message }, e.status)
    payload.logger.error({ err: e, msg: `[chat] ${action} failed` })
    return json({ error: ctx.t('auth.err.generic') }, 500)
  }
}

/** an upload from our own pages: this server's address, or the public website's (SITE_URL) that forwards here */
function sameSite(origin: string, req: Request) {
  try {
    const host = new URL(origin).host
    const ours = [req.headers.get('host'), req.headers.get('x-forwarded-host')?.split(',')[0].trim()]
    if (process.env.SITE_URL) ours.push(new URL(process.env.SITE_URL).host)
    return ours.includes(host)
  } catch { return false }
}

/** multipart uploads */
const UPLOADS = new Set(['avatar', 'image', 'voice', 'video', 'doc', 'sticker', 'room-photo', 'file', 'story-post', 'backup-put'])

/** the OddsClub mobile app (it says so with this header) */
const isApp = (req: Request) => (req.headers.get('x-oc-client') || '').toLowerCase() === 'app'

function json(data: unknown, status = 200, cookie?: string) {
  const headers = new Headers({ 'content-type': 'application/json', 'cache-control': 'no-store' })
  if (cookie) headers.append('set-cookie', cookie)
  return new Response(JSON.stringify(data), { status, headers })
}

type P = Awaited<ReturnType<typeof getPayload>>
function sessionCookie(payload: P, token: string) {
  return generatePayloadCookie({ collectionAuthConfig: payload.collections.members.config.auth, cookiePrefix: payload.config.cookiePrefix, token }) as string
}
function expiredCookie(payload: P) {
  return generateExpiredPayloadCookie({ collectionAuthConfig: payload.collections.members.config.auth, cookiePrefix: payload.config.cookiePrefix }) as string
}
