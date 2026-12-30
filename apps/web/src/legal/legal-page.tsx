import React from 'react'
import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import { iconVersion } from '@oddsclub/shared/brand'
import type { SiteLegal } from '@oddsclub/shared/site-types'
import { getSite } from '@/web/api'
import { siteMetadata } from '@/lib/site-metadata'
import { deleteAccount } from './delete-account'
import { privacy, UPDATED } from './privacy'
import type { Block, LegalDoc } from './types'
import './legal.css'

/*
 * The privacy policy and "Delete your account": plain pages in the app's colours, without the bookmakers' part of the
 * site (Google Play and Apple open them to check the app). They exist in English and French; another language of the
 * site shows the English text. Who runs TalkBie comes from the back office (Site settings → Who runs TalkBie).
 */
const DOCS = { privacy, 'delete-account': deleteAccount }
export type LegalName = keyof typeof DOCS

/** the name of the app, as in both stores (the site's own name can differ) */
const APP = 'TalkBie'

const WORDS = {
  en: {
    home: 'Home', team: 'the {app} team',
    contact: 'write to [{email}](mailto:{email}), or in the app under Settings → Help',
    noEmail: 'write to our team in the app, under Settings → Help',
    long: 'Email: [{email}](mailto:{email}). In the app: Settings → Help.', longNoEmail: 'In the app: Settings → Help.',
    del: 'Write to [{email}](mailto:{email}?subject={subject}) **from the email address of your account**, with the subject “{subjectText}”. That is how we know it is you.',
    delNoEmail: 'Our email address for this will be here soon. Until then, use the app.',
    delMore: 'If you also want the messages you sent to be deleted, say so. We delete the account within 30 days and tell you when it is done.',
    subject: 'Delete my TalkBie account',
  },
  fr: {
    home: 'Accueil', team: 'l’équipe {app}',
    contact: 'écrivez à [{email}](mailto:{email}), ou dans l’application sous Paramètres → Aide',
    noEmail: 'écrivez à notre équipe dans l’application, sous Paramètres → Aide',
    long: 'E-mail : [{email}](mailto:{email}). Dans l’application : Paramètres → Aide.', longNoEmail: 'Dans l’application : Paramètres → Aide.',
    del: 'Écrivez à [{email}](mailto:{email}?subject={subject}) **depuis l’adresse e-mail de votre compte**, avec l’objet « {subjectText} ». C’est ainsi que nous savons que c’est vous.',
    delNoEmail: 'Notre adresse e-mail pour cela sera bientôt ici. En attendant, utilisez l’application.',
    delMore: 'Si vous voulez aussi que les messages que vous avez envoyés soient supprimés, dites-le. Nous supprimons le compte sous 30 jours et vous prévenons quand c’est fait.',
    subject: 'Supprimer mon compte TalkBie',
  },
}

const fill = (s: string, v: Record<string, string>) => s.replace(/\{(\w+)\}/g, (all, k) => v[k] ?? all)

/** the language the text is in: the page's when it exists, else English */
const textLocale = (locale: string): 'en' | 'fr' => (locale.split('-')[0] === 'fr' ? 'fr' : 'en')

function valuesFor(locale: string, legal?: SiteLegal): Record<string, string> {
  const w = WORDS[textLocale(locale)], email = legal?.email || ''
  const base = { app: APP, email, subject: encodeURIComponent(w.subject), subjectText: w.subject }
  return {
    ...base,
    who: legal?.name || fill(w.team, base),
    whoStart: legal?.name || fill(w.team, base).replace(/^./, (c) => c.toUpperCase()),
    address: legal?.address ? ` (${legal.address})` : '',
    contact: fill(email ? w.contact : w.noEmail, base),
    contactLong: fill(email ? w.long : w.longNoEmail, base),
    deleteContact: fill(email ? w.del : w.delNoEmail, base),
    deleteMore: email ? w.delMore : '',
    deleteUrl: `/${locale}/delete-account`,
    privacyUrl: `/${locale}/privacy`,
    date: new Intl.DateTimeFormat(textLocale(locale), { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(UPDATED + 'T12:00:00Z')),
  }
}

/** **bold** and [words](address) as React nodes; anything else is plain text (no HTML gets through) */
function inline(raw: string): React.ReactNode[] {
  // (French puts a space before : ; ! ? and inside « »: never the end of a line)
  const text = raw.replace(/ ([:;!?»])/g, '\u00a0$1').replace(/« /g, '«\u00a0')
  const out: React.ReactNode[] = []
  let last = 0, k = 0
  for (const m of text.matchAll(/\*\*(.+?)\*\*|\[([^\]]+)\]\(((?:https:\/\/|mailto:|\/)[^)\s]*)\)/g)) {
    if (m.index > last) out.push(text.slice(last, m.index))
    if (m[1] != null) out.push(<strong key={k++}>{m[1]}</strong>)
    else out.push(<a key={k++} href={m[3]} {...(m[3].startsWith('https:') ? { target: '_blank', rel: 'noopener noreferrer' } : {})}>{m[2]}</a>)
    last = m.index + m[0].length
  }
  if (last < text.length) out.push(text.slice(last))
  return out
}

function BlockView({ b, v }: { b: Block; v: Record<string, string> }) {
  const t = (s: string) => inline(fill(s, v))
  if ('p' in b) return fill(b.p, v) ? <p>{t(b.p)}</p> : null
  if ('steps' in b) return <ol>{b.steps.map((s, i) => <li key={i}>{t(s)}</li>)}</ol>
  if ('list' in b) return <ul>{b.list.map((s, i) => <li key={i}>{t(s)}</li>)}</ul>
  const { head, rows } = b.table
  return (
    <table>
      <thead><tr>{head.map((h) => <th key={h} scope="col">{h}</th>)}</tr></thead>
      <tbody>
        {rows.map((r) => (
          <tr key={r[0]}>
            <th scope="row">{t(r[0])}</th>
            <td>{t(r[1])}</td>
            <td className={r[2] ? undefined : 'empty'}>{r[2] ? <><span className="cap" aria-hidden="true">{head[2]}</span>{t(r[2])}</> : null}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}

export async function legalMetadata(page: LegalName, locale: string): Promise<Metadata> {
  const data = await getSite(locale)
  if (!data) return {}
  const doc = DOCS[page][textLocale(locale)], v = valuesFor(locale, data.extras.legal)
  const title = page === 'privacy' ? `${doc.title} · ${APP}` : fill(doc.title, v)
  const meta = await siteMetadata(data.brand, { title, description: fill(doc.description, v), path: `/${locale}/${page}`, siteName: APP, locale, altLocales: data.languages.filter((l) => l.code !== locale).map((l) => l.code) })
  return {
    ...meta,
    alternates: { canonical: `/${locale}/${page}`, languages: { ...Object.fromEntries(data.languages.map((l) => [l.code, `/${l.code}/${page}`])), 'x-default': '/' + page } },
  }
}

export async function LegalPage({ page, locale }: { page: LegalName; locale: string }) {
  const data = await getSite(locale)
  if (!data) notFound()
  const lang = textLocale(locale), w = WORDS[lang], v = valuesFor(locale, data.extras.legal)
  const doc: LegalDoc = DOCS[page][lang]
  return (
    <div className="legal" lang={lang}>
      <header className="legal-top">
        <a className="legal-brand" href={`/${locale}`} aria-label={`${APP} · ${w.home}`}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={'/brand/icon/192?v=' + iconVersion(data.brand)} width={32} height={32} alt="" />
          <span>Talk<b>Bie</b></span>
        </a>
        {data.languages.length > 1 ? (
          <nav className="legal-langs" aria-label={data.cfg.strings['nav.language'] || 'Language'}>
            {data.languages.map((l) => <a key={l.code} href={`/${l.code}/${page}`} hrefLang={l.code} lang={l.code} aria-current={l.code === locale ? 'page' : undefined}>{l.nativeName}</a>)}
          </nav>
        ) : null}
      </header>
      <main>
        <h1>{fill(doc.title, v)}</h1>
        <p className="legal-date">{fill(doc.updated, v)}</p>
        {doc.short ? (
          <section className="legal-short" aria-labelledby="short">
            <h2 id="short">{doc.short.title}</h2>
            <ul>{doc.short.lines.map((s, i) => <li key={i}>{inline(fill(s, v))}</li>)}</ul>
          </section>
        ) : null}
        {doc.contents ? (
          <nav className="legal-toc" aria-labelledby="toc">
            <h2 id="toc">{doc.contents}</h2>
            <ol>{doc.sections.map((s) => <li key={s.id}><a href={'#' + s.id}>{s.title}</a></li>)}</ol>
          </nav>
        ) : null}
        {doc.sections.map((s) => (
          <section key={s.id} id={s.id} aria-labelledby={s.id + '-t'}>
            <h2 id={s.id + '-t'}>{s.title}</h2>
            {s.blocks.map((b, i) => <BlockView key={i} b={b} v={v} />)}
          </section>
        ))}
      </main>
      <footer className="legal-foot">
        <span>© {data.extras.year} {data.extras.legal?.name || APP}</span>
        <a href={`/${locale}/${page === 'privacy' ? 'delete-account' : 'privacy'}`}>{fill((page === 'privacy' ? deleteAccount : privacy)[lang].title, v)}</a>
      </footer>
    </div>
  )
}
