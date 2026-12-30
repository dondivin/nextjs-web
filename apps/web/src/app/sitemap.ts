import type { MetadataRoute } from 'next'
import { getLanguages } from '@/web/api'
import { siteUrl } from '@oddsclub/shared/brand'

export const dynamic = 'force-dynamic'

/** /sitemap.xml — one entry per enabled language, each listing its translations (hreflang), then the legal pages. */
export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const base = siteUrl()
  const languages = await getLanguages()
  const alternates = Object.fromEntries(languages.map((l) => [l.code, `${base}/${l.code}`]))
  const home: MetadataRoute.Sitemap = languages.map((l) => ({
    url: `${base}/${l.code}`,
    lastModified: new Date(),
    changeFrequency: 'hourly',
    priority: l.isDefault ? 1 : 0.8,
    alternates: { languages: alternates },
  }))
  const legal: MetadataRoute.Sitemap = ['privacy', 'delete-account'].flatMap((page) => languages.map((l) => ({
    url: `${base}/${l.code}/${page}`,
    changeFrequency: 'yearly' as const,
    priority: 0.3,
    alternates: { languages: Object.fromEntries(languages.map((x) => [x.code, `${base}/${x.code}/${page}`])) },
  })))
  return [...home, ...legal]
}
