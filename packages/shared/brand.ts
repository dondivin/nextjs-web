/*
 * The brand's shape and the site's address: no database here, so the website (apps/web) can use them too. The values
 * come from Site settings through getBrand (src/lib/brand.ts, API side) → GET /site-api/brand.
 */

/** Platform brand (logo, share image, colours) from Site settings. */
export type Brand = { siteName: string; logoUrl: string | null; logoId: string | null; iconUrl: string | null; iconId: string | null; shareUrl: string | null; shareId: string | null; night: string; navy: string; blue: string }

/** Changes whenever the tab icon would change: added to the icon links so browsers and search engines fetch the new one. */
export const iconVersion = (b: Pick<Brand, 'iconId' | 'logoId' | 'night'>) => (b.iconId || b.logoId || 'default') + '-' + b.night.replace('#', '')

// (this package has no Node types of its own; both apps run on Node, where `process.env` exists)
declare const process: { env: Record<string, string | undefined> }

/** Absolute base URL of the public website (share images, sitemap, invite links…): SITE_URL, else NEXT_PUBLIC_SERVER_URL (one server for both). */
export const siteUrl = () => (process.env.SITE_URL || process.env.NEXT_PUBLIC_SERVER_URL || 'http://localhost:3000').replace(/\/+$/, '')
