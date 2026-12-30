'use server'
import { revalidatePath } from 'next/cache'
import { actionUser, payloadClient, run } from '@/backoffice/lib/server'
import { chatSchema, matchSchema, siteSchema, termsSchema, type ChatForm, type Localized, type MatchForm, type SiteForm, type TermsForm } from '@/backoffice/lib/forms'
import { clearChatCache } from '@/chat/data'
import { AvatarError, dropMedia, storeBrandImage, storeHeroImage } from '@/chat/avatar'
import { cleanTheme, type ThemeValues } from '@/chat/theme'

const clean = (rows: Localized) => rows.map((r) => ({ locale: r.locale, value: r.value.trim() })).filter((r) => r.value)

/* ---------- matches (editors and moderators) ---------- */
function matchData(input: MatchForm) {
  const d = matchSchema.parse(input)
  return {
    ...d,
    league: d.league.trim(),
    // only keep what the status uses
    minute: d.status === 'live' ? d.minute : null,
    scoreHome: d.status === 'upcoming' ? null : d.scoreHome,
    scoreAway: d.status === 'upcoming' ? null : d.scoreAway,
  }
}

export async function saveMatch(id: string | null, input: MatchForm) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    const data = matchData(input)
    const existing = id ? await payload.findByID({ collection: 'matches', id, depth: 0 }) : null
    // an API-Football match: teams, times, scores and odds come from the API — the team only sets order and visibility
    const doc = existing?.source === 'api'
      ? await payload.update({ collection: 'matches', id: id as string, data: { order: data.order, active: data.active } })
      : id ? await payload.update({ collection: 'matches', id, data }) : await payload.create({ collection: 'matches', data })
    revalidatePath('/admin', 'layout')
    return String(doc.id)
  })
}

export async function setMatchActive(id: string, active: boolean) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    await payload.update({ collection: 'matches', id, data: { active } })
    revalidatePath('/admin/matches')
  })
}

export async function deleteMatch(id: string) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    const doc = await payload.findByID({ collection: 'matches', id, depth: 0 })
    if (doc.source === 'api') throw new Error('This match comes from API-Football and would come back at the next update. Switch “On the site” off instead.')
    await payload.delete({ collection: 'matches', id })
    revalidatePath('/admin', 'layout')
  })
}

/* ---------- site settings (editors) ---------- */
export async function saveSiteSettings(input: SiteForm) {
  return run(async () => {
    await actionUser('editor')
    const d = siteSchema.parse(input)
    const payload = await payloadClient()
    await payload.updateGlobal({
      slug: 'site-settings',
      data: { siteName: d.siteName, defaultPartner: d.defaultPartner || null, agentName: d.agentName, helpline: clean(d.helpline), companyLine: clean(d.companyLine), legalName: d.legalName, legalAddress: d.legalAddress, privacyEmail: d.privacyEmail || null, seoDescription: clean(d.seoDescription) },
    })
    clearChatCache()
    revalidatePath('/admin', 'layout')
  })
}

/* ---------- chat settings (moderators) ---------- */
export async function saveChatSettings(input: ChatForm) {
  return run(async () => {
    await actionUser('moderator')
    const d = chatSchema.parse(input)
    const words = [...new Set(d.bannedWords.split(/[\n,]+/).map((w) => w.trim()).filter(Boolean))]
    const payload = await payloadClient()
    await payload.updateGlobal({
      slug: 'chat-settings',
      data: {
        slowModeSeconds: d.slowModeSeconds,
        maxLength: d.maxLength,
        voiceMaxSeconds: d.voiceMaxSeconds,
        mediaRetentionDays: d.mediaRetentionDays,
        privateChats: { pictures: d.pmPictures, voice: d.pmVoice, forward: d.pmForward },
        bannedWords: words.map((word) => ({ word })),
      },
    })
    clearChatCache()
    revalidatePath('/admin', 'layout')
  })
}

/* ---------- terms and agreements (moderators) ---------- */
export async function saveTerms(input: TermsForm) {
  return run(async () => {
    await actionUser('moderator')
    const d = termsSchema.parse(input)
    const payload = await payloadClient()
    await payload.updateGlobal({
      slug: 'chat-settings',
      data: { rules: d.rules.map((r) => ({ icon: r.icon as never, title: clean(r.title), body: clean(r.body) })).filter((r) => r.title.length || r.body.length) },
    })
    clearChatCache()
    revalidatePath('/admin', 'layout')
  })
}

/** The default chat theme's changes (Chat theme page): checked in src/chat/theme.ts, only what differs from the defaults is kept. */
export async function saveChatTheme(values: ThemeValues) {
  return run(async () => {
    await actionUser('moderator')
    const payload = await payloadClient()
    await payload.updateGlobal({ slug: 'chat-settings', data: { chatTheme: cleanTheme(values) } })
    revalidatePath('/', 'layout')
  })
}

/** Media clean-up now (moderators): deletes chat pictures / voice messages older than the saved number of days. */
export async function runMediaCleanupNow() {
  return run(async () => {
    await actionUser('moderator')
    const { runMediaCleanup } = await import('@/chat/cleanup')
    const r = await runMediaCleanup(await payloadClient())
    revalidatePath('/admin/settings/chat')
    return r
  })
}

/* ---------- brand images (editors): logo + link-preview image ---------- */
export async function setBrandImage(kind: 'logo' | 'share' | 'hero' | 'icon', fd: FormData | null) {
  return run(async () => {
    await actionUser('editor')
    const payload = await payloadClient()
    const site = await payload.findGlobal({ slug: 'site-settings', depth: 0 })
    const field = kind === 'logo' ? 'logo' : kind === 'icon' ? 'icon' : kind === 'hero' ? 'heroImage' : 'shareImage'
    const old = site[field]
    const file = fd?.get('file')
    let id: string | number | null = null
    let transparent: boolean | undefined
    if (file instanceof File && file.size > 0) {
      try {
        if (kind === 'hero') ({ id, transparent } = await storeHeroImage(payload, file))
        else id = await storeBrandImage(payload, file, kind)
      } catch (e) {
        if (e instanceof AvatarError) {
          if (kind === 'hero') throw new Error(e.message === 'tooBig' ? 'That picture is over 10 MB.' : 'That file can’t be used. Use a PNG or WebP with a transparent background.')
          throw new Error(e.message === 'tooBig' ? 'That image is over 5 MB.' : 'That file can’t be used. Try SVG, PNG or JPG.')
        }
        throw e
      }
    }
    await payload.updateGlobal({ slug: 'site-settings', data: { [field]: id } })
    if (old) await dropMedia(payload, old)
    revalidatePath('/admin', 'layout')
    return { transparent }
  })
}
