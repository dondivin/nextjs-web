import { iconVersion } from '@oddsclub/shared/brand'
import type { SitePayload } from '@oddsclub/shared/site-types'
import { APP_NAME, appText } from '@/site/store-badges'

/** The top of a plain page (legal pages, a group's invite): the app's name, and the same page (`path`) in the site's other languages. */
export function PlainTop({ data, locale, path }: { data: SitePayload; locale: string; path: string }) {
  return (
    <header className="legal-top">
      <a className="legal-brand" href={`/${locale}`} aria-label={`${APP_NAME} · ${appText(locale, 'home')}`}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={'/brand/icon/192?v=' + iconVersion(data.brand)} width={32} height={32} alt="" />
        <span>Talk<b>Bie</b></span>
      </a>
      {data.languages.length > 1 ? (
        <nav className="legal-langs" aria-label={data.cfg.strings['nav.language'] || 'Language'}>
          {data.languages.map((l) => <a key={l.code} href={`/${l.code}/${path}`} hrefLang={l.code} lang={l.code} aria-current={l.code === locale ? 'page' : undefined}>{l.nativeName}</a>)}
        </nav>
      ) : null}
    </header>
  )
}
