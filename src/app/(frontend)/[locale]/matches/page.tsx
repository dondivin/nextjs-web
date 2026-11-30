import type { Metadata } from 'next'
import { loadSite, payloadClient } from '@/i18n/data'
import { renderSite } from '@/site/render-site'
import { siteMetadata } from '@/lib/site-metadata'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string }> }

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { locale } = await params
  const data = await loadSite(locale)
  if (!data) return {}
  const s = data.cfg.strings, siteName = data.cfg.siteName
  const payload = await payloadClient()
  const title = `${s['mp.title'] || 'All matches'} · ${siteName}`
  const description = (s['board.note'] || '').slice(0, 200)
  const meta = await siteMetadata(payload, { title, description, path: '/' + locale + '/matches', siteName, locale, altLocales: data.languages.filter((l) => l.code !== locale).map((l) => l.code) })
  return {
    ...meta,
    alternates: { canonical: '/' + locale + '/matches', languages: Object.fromEntries(data.languages.map((l) => [l.code, '/' + l.code + '/matches'])) },
  }
}

/** /<locale>/matches: the site with the All matches page open (filters: ?sport=&status=&country=&league=&q=). */
export default async function MatchesPage({ params }: Params) {
  const { locale } = await params
  return renderSite(locale, undefined, 'matches')
}
