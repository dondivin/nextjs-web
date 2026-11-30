import type { Metadata } from 'next'
import { loadSite, payloadClient } from '@/i18n/data'
import { renderSite } from '@/site/render-site'
import { siteMetadata } from '@/lib/site-metadata'
import { loadBio } from '@/site/bio-data'
import { siteUrl } from '@/lib/brand'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string }> }

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { locale } = await params
  const data = await loadSite(locale)
  if (!data) return {}
  const payload = await payloadClient()
  const bio = await loadBio(payload, locale, data.defaultLocale)
  if (!bio) return {}
  const siteName = data.cfg.siteName
  const who = bio.name || bio.fullName
  const title = bio.headline ? `${who} — ${bio.headline}` : `${who} · ${siteName}`
  const description = (bio.intro[0] || bio.headline || '').slice(0, 200)
  const image = bio.photo ? { url: bio.photo.url, width: bio.photo.w || undefined, height: bio.photo.h || undefined } : null
  const meta = await siteMetadata(payload, { title, description, path: '/' + locale + '/about', siteName, locale, image, altLocales: data.languages.filter((l) => l.code !== locale).map((l) => l.code) })
  return {
    ...meta,
    alternates: { canonical: '/' + locale + '/about', languages: Object.fromEntries(data.languages.map((l) => [l.code, '/' + l.code + '/about'])) },
  }
}

/** /<locale>/about: the site with the owner's biography open. */
export default async function AboutPage({ params }: Params) {
  const { locale } = await params
  const site = await renderSite(locale, undefined, 'about')
  // structured data for search engines: who the page is about
  const data = await loadSite(locale)
  const bio = data ? await loadBio(await payloadClient(), locale, data.defaultLocale) : null
  const person = bio && {
    '@context': 'https://schema.org', '@type': 'Person',
    name: bio.fullName || bio.name, alternateName: bio.name && bio.fullName && bio.name !== bio.fullName ? bio.name : undefined,
    description: bio.headline || undefined, url: siteUrl() + '/' + locale + '/about',
    image: bio.photo ? (bio.photo.url.startsWith('http') ? bio.photo.url : siteUrl() + bio.photo.url) : undefined,
  }
  return (
    <>
      {person ? <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(person).replace(/</g, '\\u003c') }} /> : null}
      {site}
    </>
  )
}
