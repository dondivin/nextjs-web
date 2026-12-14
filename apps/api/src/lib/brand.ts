import type { Payload } from 'payload'
import { pickLocalized } from '../fields/localizedText'

import type { Brand } from '@oddsclub/shared/brand'
export { iconVersion, siteUrl, type Brand } from '@oddsclub/shared/brand'

const urlOf = (x: unknown) => (x && typeof x === 'object' && 'url' in x ? ((x as { url?: string | null }).url || null) : null)
const idOf = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : null)

export async function getBrand(payload: Payload): Promise<Brand> {
  const site = await payload.findGlobal({ slug: 'site-settings', depth: 2 })
  const dp = site.defaultPartner && typeof site.defaultPartner === 'object' ? site.defaultPartner : null
  return {
    siteName: site.siteName || 'OddsClub',
    logoUrl: urlOf(site.logo),
    logoId: idOf(site.logo),
    iconUrl: urlOf(site.icon),
    iconId: idOf(site.icon),
    shareUrl: urlOf(site.shareImage),
    shareId: idOf(site.shareImage),
    night: dp?.colors?.night || '#081A30',
    navy: dp?.colors?.navy || '#0D2747',
    blue: dp?.colors?.blue || '#2F6FE0',
  }
}

export async function seoDescription(payload: Payload, locale: string, def: string, fallback: string) {
  const site = await payload.findGlobal({ slug: 'site-settings', depth: 0 })
  return pickLocalized(site.seoDescription, locale, def) || fallback
}
