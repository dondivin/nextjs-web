/**
 * "Get the app": the App Store and Google Play badges that replaced the website's chat and its sign-in.
 *
 * The links come from the website's environment (APP_STORE_URL, PLAY_STORE_URL: see .env.example), read on the server in
 * render-site.tsx. Google Play falls back to the app's own listing (its package name); a store with no link yet shows its
 * badge greyed out with "Coming soon" instead of a dead link.
 */

export type StoreLinks = { ios: string; android: string }

/** The name of the app, as in both stores (the site's own name can differ). */
export const APP_NAME = 'TalkBie'

/** The app's package name on Google Play (apps/mobile/android/app/build.gradle.kts applicationId). */
const ANDROID_PACKAGE = 'com.talkbie.app'

const httpsOnly = (u: string | undefined) => (u && /^https:\/\/\S+$/.test(u.trim()) ? u.trim() : '')

/** Read the store links from the environment (server side). */
export function storeLinks(): StoreLinks {
  return {
    ios: httpsOnly(process.env.APP_STORE_URL),
    android: httpsOnly(process.env.PLAY_STORE_URL) || `https://play.google.com/store/apps/details?id=${ANDROID_PACKAGE}`,
  }
}

/* Built-in wording until the back office has these texts (the API seeds the same keys: apps/api/src/i18n/strings.ts). */
const TEXT: Record<string, Record<string, string>> = {
  en: {
    'home': 'Home',
    'getapp.get': 'Get the app',
    'getapp.title': 'The chat lives in the app',
    'getapp.body': 'Rooms for every match, private chats, calls and stories: all in the {siteName} app.',
    'getapp.ios.small': 'Download on the',
    'getapp.ios': 'App Store',
    'getapp.android.small': 'Get it on',
    'getapp.android': 'Google Play',
    'getapp.soon': 'Coming soon',
    'signin.title': 'Open this link on your phone',
    'signin.body': 'This sign-in link opens the {siteName} app on the phone where you asked for the code. If you are reading this on a computer, type the 6-digit code from the email in the app instead.',
    'signin.noapp': "Don't have the app yet?",
    'invite.how': 'To join, get the {siteName} app on your phone, then tap the invite link again.',
  },
  fr: {
    'home': 'Accueil',
    'getapp.get': "Télécharger l'app",
    'getapp.title': "Le chat est dans l'app",
    'getapp.body': "Un salon pour chaque match, les discussions privées, les appels et les stories : tout est dans l'app {siteName}.",
    'getapp.ios.small': 'Télécharger dans',
    'getapp.ios': "l'App Store",
    'getapp.android.small': 'Disponible sur',
    'getapp.android': 'Google Play',
    'getapp.soon': 'Bientôt disponible',
    'signin.title': 'Ouvrez ce lien sur votre téléphone',
    'signin.body': "Ce lien de connexion ouvre l'app {siteName} sur le téléphone où vous avez demandé le code. Si vous lisez ceci sur un ordinateur, tapez plutôt dans l'app le code à 6 chiffres de l'e-mail.",
    'signin.noapp': "Vous n'avez pas encore l'app ?",
    'invite.how': "Pour rejoindre, installez l'app {siteName} sur votre téléphone, puis touchez à nouveau le lien d'invitation.",
  },
}

export function appText(locale: string, key: string): string {
  return (TEXT[locale] && TEXT[locale][key]) || TEXT.en[key] || key
}

const AppleLogo = () => (
  <svg viewBox="0 0 24 24" aria-hidden="true" className="sb-logo">
    <path
      fill="currentColor"
      d="M16.37 12.62c-.02-2.2 1.8-3.26 1.88-3.31-1.02-1.5-2.62-1.7-3.19-1.72-1.36-.14-2.65.8-3.34.8-.69 0-1.75-.78-2.88-.76-1.48.02-2.85.86-3.61 2.19-1.54 2.67-.39 6.62 1.11 8.79.73 1.06 1.61 2.25 2.75 2.2 1.1-.04 1.52-.71 2.86-.71 1.33 0 1.71.71 2.88.69 1.19-.02 1.94-1.08 2.67-2.14.84-1.23 1.19-2.42 1.21-2.48-.03-.01-2.32-.89-2.34-3.55zM14.18 6.16c.61-.74 1.02-1.76.91-2.78-.88.04-1.94.59-2.57 1.32-.56.65-1.06 1.69-.93 2.69.98.08 1.98-.5 2.59-1.23z"
    />
  </svg>
)

const PlayLogo = () => (
  <svg viewBox="0 0 24 24" aria-hidden="true" className="sb-logo">
    <path fill="#00D7FE" d="M3.6 2.3c-.3.3-.4.7-.4 1.3v16.8c0 .6.1 1 .4 1.3l.1.1 9.4-9.4v-.2L3.7 2.2z" />
    <path fill="#FFCE00" d="M16.2 15.5l-3.1-3.1v-.2l3.1-3.1.1.1 3.7 2.1c1.1.6 1.1 1.6 0 2.2l-3.7 2.1z" />
    <path fill="#FF3A44" d="M16.3 15.4L13.1 12.3l-9.5 9.4c.4.4.9.4 1.6.1l11.1-6.4" />
    <path fill="#00F076" d="M16.3 9.2L5.2 2.8c-.7-.4-1.2-.3-1.6.1l9.5 9.4z" />
  </svg>
)

function Badge({ href, small, big, logo, soon }: { href: string; small: string; big: string; logo: React.ReactNode; soon: string }) {
  const inner = (
    <>
      {logo}
      <span className="sb-text">
        <small>{href ? small : soon}</small>
        <b>{big}</b>
      </span>
    </>
  )
  return href ? (
    <a className="store-badge" href={href} target="_blank" rel="noopener noreferrer">
      {inner}
    </a>
  ) : (
    <span className="store-badge is-soon" aria-disabled="true">
      {inner}
    </span>
  )
}

export function StoreBadges({ apps, tf }: { apps: StoreLinks; tf: (k: string) => string }) {
  return (
    <div className="store-badges">
      <Badge href={apps.ios} small={tf('getapp.ios.small')} big={tf('getapp.ios')} logo={<AppleLogo />} soon={tf('getapp.soon')} />
      <Badge href={apps.android} small={tf('getapp.android.small')} big={tf('getapp.android')} logo={<PlayLogo />} soon={tf('getapp.soon')} />
    </div>
  )
}
