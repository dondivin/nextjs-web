import { notFound } from 'next/navigation'
import Site from '@/site/Site'
import { LanguageSwitcher } from '@/site/LanguageSwitcher'
import { getSite } from '@/web/api'
import { siteUrl } from '@oddsclub/shared/brand'
import { storeLinks } from '@/site/store-badges'

/**
 * The public site for one language. `/[locale]` renders it normally; `/[locale]/matches` the same with the All matches
 * page open. The website has no chat (it lives in the mobile app): only `/[locale]/chat/join-<token>`, a group's invite, has a page (src/invite); other `/[locale]/chat…` redirect home.
 */
export async function renderSite(locale: string, page?: 'matches' | 'about') {
  const data = await getSite(locale)
  if (!data) notFound()
  const switcher = (
    <LanguageSwitcher
      current={locale}
      label={data.cfg.strings['nav.language'] || 'Language'}
      languages={data.languages.map((l) => ({ code: l.code, nativeName: l.nativeName, iconUrl: l.iconUrl }))}
    />
  )
  const brand = data.brand
  // the owner's biography (/<locale>/about): null when switched off → no page panel, no menu link
  const bio = data.bio
  if (page === 'about' && !bio) notFound()
  const base = siteUrl()
  // first-screen picture: each partner's own (none = no picture); the engine swaps it when the partner changes
  const cfg = data.cfg
  const firstPartner = cfg.partners.find((p) => p.id === cfg.defaultPartner) || cfg.partners[0]
  const hero = firstPartner?.hero || null
  const anyHero = cfg.partners.some((p) => p.hero)
  // structured data: lets search engines show the site name and logo
  const jsonLd = [
    { '@context': 'https://schema.org', '@type': 'Organization', name: data.cfg.siteName, url: base, logo: base + '/brand/icon/512' },
    { '@context': 'https://schema.org', '@type': 'WebSite', name: data.cfg.siteName, url: base + '/' + locale, inLanguage: locale },
  ]
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd).replace(/</g, '\\u003c') }} />
      <Site cfg={cfg} initial={data.initial} extras={data.extras} languageSwitcher={switcher} logoUrl={brand.logoUrl} hero={hero} anyHero={anyHero} page={page} bio={bio} apps={storeLinks()} />
    </>
  )
}
