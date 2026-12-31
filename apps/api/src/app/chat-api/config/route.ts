import config from '@payload-config'
import { getPayload } from 'payload'
import { getLanguages, loadSite } from '@/i18n/data'
import { nativePush } from '@/chat/push'
import { gifConfig } from '@/chat/gifs'
import { mapConfig } from '@/chat/maps'
import { translateConfig } from '@/chat/translate'

export const dynamic = 'force-dynamic'
export const runtime = 'nodejs'

/**
 * GET /chat-api/config?locale=fr — everything the mobile app needs to draw the chat that the website gets rendered into
 * its page (src/i18n/data.ts): every UI text in that language, the chat's settings and house rules, team stickers,
 * wallpapers, the matches on the board, the default theme's values, the languages, and which notifications work.
 * Public (the same for everyone); the app keeps a copy and asks again when it starts or the language changes.
 * An unknown language gives the default one (`locale` in the answer says which).
 */
export async function GET(req: Request) {
  const asked = (new URL(req.url).searchParams.get('locale') || req.headers.get('x-oc-locale') || '').trim()
  const langs = await getLanguages()
  const locale = langs.some((l) => l.code === asked) ? asked : (langs.find((l) => l.isDefault) || langs[0]).code
  const site = await loadSite(locale)
  if (!site) return Response.json({ error: 'Not found' }, { status: 404 })
  const { cfg, languages, defaultLocale, chatTheme } = site
  const { pushKey, ...chat } = cfg.chat
  return Response.json(
    {
      ok: true,
      locale,
      defaultLocale,
      dir: site.language.dir,
      languages: languages.map((l) => ({ code: l.code, name: l.name, nativeName: l.nativeName, dir: l.dir, isDefault: l.isDefault, iconUrl: l.iconUrl })),
      siteName: cfg.siteName,
      agentName: cfg.agentName || null,
      // the public website: the app builds invite links on it (<siteUrl>/<lang>/chat/join-<token>)
      siteUrl: (process.env.SITE_URL || '').replace(/\/+$/, '') || null,
      chat,
      strings: cfg.strings,
      stickers: cfg.stickers || [],
      wallpapers: cfg.wallpapers || [],
      // GIFs: the key the app asks KLIPY with (null: no GIFs)
      gifs: gifConfig(),
      // maps: where the app loads their pictures from (null: no maps)
      maps: mapConfig(),
      // messages of open rooms in another language, by Google (null: only what the phone can do)
      translate: translateConfig(locale),
      matches: cfg.matches,
      theme: chatTheme,
      // notifications: web = the VAPID key for browsers; native = the phone services this server can send through
      push: { web: pushKey || null, native: nativePush() },
      // J12: the oldest app version that may chat, and where to update it
      app: await mobileApp(),
    },
    { headers: { 'cache-control': 'public, max-age=60, stale-while-revalidate=300', vary: 'x-oc-locale' } },
  )
}

/** J12 Chat settings → Mobile app (empty = no minimum). */
async function mobileApp() {
  const payload = await getPayload({ config })
  const s = (await payload.findGlobal({ slug: 'chat-settings', depth: 0 }).catch(() => null)) as { mobileApp?: { minVersion?: string | null; iosUrl?: string | null; androidUrl?: string | null } } | null
  const a = s?.mobileApp
  const clean = (v?: string | null) => (v && v.trim() ? v.trim() : null)
  return { minVersion: clean(a?.minVersion), ios: clean(a?.iosUrl), android: clean(a?.androidUrl) }
}
