import type { Metadata } from 'next'
import { headers } from 'next/headers'
import { getLanguages, getSite } from '@/web/api'
import { appText, StoreBadges, storeLinks } from '@/site/store-badges'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'Sign in', robots: { index: false, follow: false } }

/**
 * /signin#<id>.<secret>: the link in the sign-in email (apps/api/src/chat/auth.ts). On a phone with the app, Android App
 * Links / iOS Universal Links open the app directly (/.well-known/assetlinks.json, apple-app-site-association) and this
 * page is never seen. Otherwise it says what to do. The secret is after "#": browsers never send that part to a server,
 * and this page reads nothing from it.
 */
export default async function SignInLink() {
  const languages = await getLanguages()
  const codes = languages.map((l) => l.code)
  const accept = (await headers()).get('accept-language') || ''
  const locale = accept.split(',').map((p) => p.split(';')[0].trim().toLowerCase().split('-')[0]).find((c) => codes.includes(c) && ['en', 'fr'].includes(c)) || 'en'
  const siteName = (await getSite(locale))?.cfg.siteName || 'OddsClub'
  const tf = (k: string) => appText(locale, k).replace('{siteName}', siteName)
  return (
    <main style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: 24, background: '#0b0d12', color: '#f3f5f9', fontFamily: 'Manrope, system-ui, sans-serif' }}>
      <div style={{ maxWidth: 440, textAlign: 'center' }}>
        <h1 style={{ fontSize: 26, margin: '0 0 12px' }}>{tf('signin.title')}</h1>
        <p style={{ opacity: 0.8, lineHeight: 1.55, margin: '0 0 28px' }}>{tf('signin.body')}</p>
        <p style={{ fontWeight: 700, margin: '0 0 12px' }}>{tf('signin.noapp')}</p>
        <div style={{ display: 'flex', justifyContent: 'center' }}>
          <StoreBadges apps={storeLinks()} tf={tf} />
        </div>
      </div>
    </main>
  )
}
