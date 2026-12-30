'use client'
/*
 * Public site markup — mirrors design/prototype/oddsclub-prototype.html (lines 694–884).
 * Every id / class / data-attribute is kept identical: site.css and the engine depend on them.
 * All visible text comes from `cfg.strings` (translations in the database).
 */
import React, { useEffect } from 'react'
import { rich, plain } from '@/i18n/rich'
import { startEngine } from './engine/engine'
import { StoreBadges, appText, type StoreLinks } from './store-badges'
import type { EngineConfig } from '@oddsclub/shared/engine-types'
import type { BioLine, BioSection, BioView, SiteExtras, SiteInitial } from '@oddsclub/shared/site-types'

type Props = { cfg: EngineConfig; initial: SiteInitial; extras: SiteExtras; languageSwitcher?: React.ReactNode; logoUrl?: string | null; hero?: { url: string; w: number; h: number } | null; anyHero?: boolean; apps: StoreLinks; page?: 'matches' | 'about'; bio?: BioView | null }

const I = {
  phone: (
    <>
      <rect x="6" y="2.5" width="12" height="19" rx="2.5" />
      <path d="M10.5 18.5h3" />
    </>
  ),
  chat: <path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z" />,
  copy: (
    <>
      <rect x="8" y="8" width="12" height="12" rx="2" />
      <path d="M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3" />
    </>
  ),
  shieldCheck: (
    <>
      <path d="M12 3l8 4v5c0 4.5-3.4 8-8 9-4.6-1-8-4.5-8-9V7z" />
      <path d="M9 12l2 2 4-4" />
    </>
  ),
}
function Icon({ children, className = 'icon' }: { children: React.ReactNode; className?: string }) {
  return (
    <svg className={className} viewBox="0 0 24 24" aria-hidden="true">
      {children}
    </svg>
  )
}
/** The platform logo (Site settings → Brand), or the default lightning mark. */
function BrandMark({ logoUrl }: { logoUrl?: string | null }) {
  if (logoUrl)
    return (
      <span className="brand-mark has-logo" aria-hidden="true">
        <img src={logoUrl} alt="" />
      </span>
    )
  return (
    <span className="brand-mark" aria-hidden="true">
      <svg viewBox="0 0 24 24" fill="none" stroke="#fff" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <path d="M13 3L5 14h6l-1 7 8-11h-6z" />
      </svg>
    </span>
  )
}

export default function Site({ cfg, initial, extras, languageSwitcher, logoUrl, hero, anyHero, page, bio, apps }: Props) {
  const s = cfg.strings
  const t = (k: string) => (s[k] != null ? s[k] : k)
  // the "Get the app" texts: from the back office once the API has them, else the built-in wording (store-badges.tsx)
  const tf = (k: string) => (s[k] != null ? s[k] : appText(cfg.locale, k))
  const p = (k: string, v: Record<string, string | number> = {}) => plain(t(k), v)
  const tok = {
    bookmaker: <span className="js-bookmaker">{initial.bookmaker}</span>,
    code: <span className="js-code">{initial.promo}</span>,
    bonus: <span className="js-bonus">{initial.bonus}</span>,
    payments: <span className="js-pay">{initial.payments}</span>,
    siteName: cfg.siteName,
    helpline: extras.helpline,
    year: String(extras.year),
  }
  const r = (k: string) => rich(t(k), tok)
  /* Parts that need a value from the back office (promo code, bonus, payments, sign-up / terms links) carry
     data-need="code bonus …" (shown if ANY of them is set; "!code" = only when there is no code). Empty → hidden, here on
     the first paint and again by the engine (applySite) whenever the partner changes. */
  const have: Record<string, boolean> = { code: !!initial.promo, bonus: !!initial.bonus, pay: !!initial.payments, signup: !!initial.signupUrl, terms: !!initial.termsUrl }
  const need = (keys: string) => ({ 'data-need': keys, hidden: !keys.split(' ').some((k) => (k[0] === '!' ? !have[k.slice(1)] : have[k])) })

  useEffect(() => {
    startEngine(cfg)
  }, [cfg])

  return (
    <>
      <canvas id="phone3d" aria-hidden="true"></canvas>
      <button className="to-top" id="toTop" type="button" aria-label={t('toTop.aria')}>
        <svg className="ring" viewBox="0 0 56 56" aria-hidden="true">
          <circle className="track" cx="28" cy="28" r="25" />
          <circle className="prog" id="toTopProg" cx="28" cy="28" r="25" />
        </svg>
        <svg className="icon arrow" viewBox="0 0 24 24" aria-hidden="true">
          <path d="M12 19V5M6 11l6-6 6 6" />
        </svg>
      </button>

      <header className="nav">
        <a className="brand" href="#top">
          <BrandMark logoUrl={logoUrl} />
          {cfg.siteName}
        </a>
        <nav className="nav-links" aria-label={t('nav.mainAria')}>
          <a href="#join" {...need('signup code bonus')}>{t('nav.bonus')}</a>
          <a href="#matchday">{t('nav.odds')}</a>
          {bio ? <a href={`/${cfg.locale}/about`}>{t('nav.about')}</a> : null}
          {languageSwitcher}
          <a href="#app" className="btn btn-primary">
            <Icon>{I.phone}</Icon>
            {tf('getapp.get')}
          </a>
        </nav>
      </header>

      <main id="top">
        <section className="hero" aria-labelledby="h1">
          <div className="pitch-lines" aria-hidden="true"></div>
          <div className="beam l" aria-hidden="true"></div>
          <div className="beam r" aria-hidden="true"></div>
          {(hero || anyHero) && (
            // first-screen person picture (partner's own, else Site settings → First screen picture): decorative.
            // Rendered (hidden) even when the first partner has none, so the engine can show another partner's picture.
            // eslint-disable-next-line @next/next/no-img-element
            <img className="hero-person" src={hero?.url} hidden={!hero} alt="" aria-hidden="true" width={hero?.w || undefined} height={hero?.h || undefined} fetchPriority="high" decoding="async" />
          )}
          <div className="partners" id="partners" role="group" aria-label={t('hero.partnersAria')}>
            <span className="lbl">{t('hero.partnerLabel')}</span>
            <span className="p-pill" id="pPill" aria-hidden="true"></span>
          </div>
          <div className="p-word" id="pWord" aria-hidden="true">
            {initial.bookmaker}
          </div>
          <div className="drag-zone" id="dragZone" aria-hidden="true">
            <span className="drag-hint" id="dragHint">
              <Icon>
                <path d="M8 7l-5 5 5 5M16 7l5 5-5 5" />
              </Icon>
              {t('hero.dragHint')}
            </span>
          </div>
          {/* live & upcoming matches circling the 3D phone (engine.ts "Hero ring"): the board's own match cards on a tilted
              ring, under the phone (it covers the ones passing behind it); each card and "All matches" lead to the board */}
          <div className="hring" id="hRing" role="region" aria-label={t('hero.rail')} hidden></div>
          <a className="hring-all" id="hRingAll" href="#matchday" hidden>
            {t('hero.allMatches')}
            <i aria-hidden="true">
              <Icon><path d="M5 12h14M13 6l6 6-6 6" /></Icon>
            </i>
          </a>
          <h1 className="headline" id="h1">
            <span className="ln">
              <span>{t('hero.headline.1')}</span>
            </span>
            <span className="ln">
              <span>{t('hero.headline.2')}</span>
            </span>
          </h1>
          <div className="fallback" aria-hidden="true"></div>
          <div className="hero-foot">
            <p>{r('hero.intro')}</p>
            <div className="hero-cta" {...need('signup code')}>
              <a className="btn btn-primary js-signup" href={initial.signupUrl || '#join'} {...need('signup')}>
                {t('hero.claim')}
              </a>
              <button className="promo" type="button" data-copy-code="" {...need('code')}>
                <span className="lbl">{t('promo.label')}</span>
                <b className="js-code">{initial.promo}</b>
                <Icon>{I.copy}</Icon>
                <span className="sr">{t('promo.copyAria')}</span>
              </button>
            </div>
          </div>
        </section>

        <section className="features" id="features" aria-labelledby="fh">
          <div className="pin">
            <div className="f-head">
              <span className="eyebrow">{t('features.eyebrow')}</span>
              <h2 id="fh">{t('features.title')}</h2>
            </div>
            <div className="f-grid">
              <div className="f-col left">
                <div className="callout" data-i="0">
                  <span className="ic">
                    <Icon>
                      <rect x="3" y="8" width="18" height="13" rx="2" />
                      <path d="M12 8v13M3 12h18M12 8c-2-4-6-4-6-1.5S10 8 12 8zM12 8c2-4 6-4 6-1.5S14 8 12 8z" />
                    </Icon>
                  </span>
                  <h3>{t('features.bonus.title')}</h3>
                  <p>{r('features.bonus.body')}</p>
                  <span className="rule"></span>
                </div>
                <div className="callout" data-i="2">
                  <span className="ic">
                    <Icon>{I.chat}</Icon>
                  </span>
                  <h3>{t('features.chat.title')}</h3>
                  <p>{r('features.chat.body')}</p>
                  <span className="rule"></span>
                </div>
              </div>
              <div className="spacer" aria-hidden="true"></div>
              <div className="f-col">
                <div className="callout" data-i="1">
                  <span className="ic">
                    <Icon>
                      <path d="M4 19V5M4 19h16M8 15l4-4 3 3 5-6" />
                    </Icon>
                  </span>
                  <h3>{t('features.odds.title')}</h3>
                  <p>{r('features.odds.body')}</p>
                  <span className="rule"></span>
                </div>
                <div className="callout" data-i="3">
                  <span className="ic">
                    <Icon>{I.shieldCheck}</Icon>
                  </span>
                  <h3>{t('features.safe.title')}</h3>
                  <p>{r('features.safe.body')}</p>
                  <span className="rule"></span>
                </div>
              </div>
            </div>
            <div className="dots" aria-hidden="true">
              <i></i>
              <i></i>
              <i></i>
              <i></i>
            </div>
          </div>
        </section>

        <section className="join" id="join" aria-labelledby="jh" {...need('signup code bonus')}>
          <div className="wrap join-grid">
            <div className="join-copy">
              <span className="eyebrow">{r('join.eyebrow')}</span>
              <h2 className="big" id="jh">
                {r('join.title')}
              </h2>
              <ol className="steps">
                {[1, 2, 3].map((n) => (
                    // step 1 = "use our button" (needs the sign-up link), step 2 = "enter the code"; numbered as shown
                    <li key={n} {...(n === 1 ? need('signup') : n === 2 ? need('code') : {})}>
                      <span className="n">{[1, 2, 3].filter((k) => k <= n && (k === 3 || (k === 1 ? have.signup : have.code))).length}</span>
                      <div>
                        <b>{r(`join.step${n}.title`)}</b>
                        <span {...(n === 3 ? need('pay') : {})}>{r(`join.step${n}.body`)}</span>
                      </div>
                    </li>
                  ))}
              </ol>
              <div className="join-cta" {...need('signup terms')}>
                <a className="btn btn-primary js-signup" href={initial.signupUrl || '#join'} {...need('signup')}>
                  <span {...need('code')}>{t('join.signup')}</span>
                  <span {...need('!code')}>{t('join.signupNoCode')}</span>
                </a>
                <a className="btn-text js-terms" href={initial.termsUrl || '#join'} {...need('terms')}>
                  {t('join.terms')}
                </a>
              </div>
            </div>
            <div className="codecard" aria-labelledby="ccl" {...need('code bonus')}>
              <span className="cc-label" id="ccl" {...need('code')}>
                {t('join.codeLabel')}
              </span>
              <b className="cc-code js-code" {...need('code')}>{initial.promo}</b>
              <button className="btn btn-secondary" type="button" data-copy-code="" {...need('code')}>
                <Icon>{I.copy}</Icon>
                {t('join.copy')}
              </button>
              <div className="cc-bonus" {...need('bonus')}>
                <span>{t('join.bonusLabel')}</span>
                <b className="js-bonus">{initial.bonus}</b>
              </div>
              <p className="cc-small">{t('join.small')}</p>
            </div>
          </div>
        </section>

        <section className="board" id="matchday" aria-labelledby="bh">
          <div className="wrap">
            <div className="board-head">
              <h2 className="big" id="bh">
                {r('board.title')}
              </h2>
              <p className="board-note">{t('board.note')}</p>
            </div>
            {/* the chat lives in the mobile app now: this card sends people to the stores (#app; old /chat links land here too) */}
            <div className="lounge-cta app-cta" id="app">
              <div className="who">
                <span className="bubbleic">
                  <Icon>{I.chat}</Icon>
                </span>
                <div>
                  <b>{tf('getapp.title')}</b>
                  <span>{plain(tf('getapp.body'), { siteName: cfg.siteName })}</span>
                </div>
              </div>
              <StoreBadges apps={apps} tf={tf} />
            </div>
            <div className="sport-tabs" id="sportTabs" role="group" aria-label={t('board.sportsAria')}></div>
            <div className="matches" id="matches">
              <div className="empty">{t('board.empty')}</div>
            </div>
            {/* the board shows the first 5 of the chosen tab; this opens the All matches page (filled in by the engine) */}
            <div className="board-more">
              <a className="btn btn-secondary" id="seeAll" href={`/${cfg.locale}/matches`} hidden>
                {t('mp.title')}
              </a>
            </div>
          </div>
        </section>
      </main>

      <footer>
        <div className="wrap">
          <div className="rg" role="note">
            <span className="age">18+</span>
            <p>{r(extras.helpline ? 'footer.rg' : 'footer.rgNoHelpline')}</p>
          </div>
          <p className="disclose">{r('footer.disclose')}</p>
          <div className="foot">
            <span>{p('footer.copyright', { year: extras.year, siteName: cfg.siteName })}</span>
            {extras.company ? <span>{extras.company}</span> : null}
            <a className="foot-about" href={`/${cfg.locale}/privacy`}>{t('footer.privacy')}</a>
            {bio ? <a className="foot-about" href={`/${cfg.locale}/about`}>{t('nav.about')} · {bio.name || bio.fullName}</a> : null}
          </div>
        </div>
      </footer>

      {/* ================= ALL MATCHES (/<locale>/matches) — a page over the site; engine.ts "All matches page" ================= */}
      <section className={'mp' + (page === 'matches' ? ' open' : '')} id="allMatches" aria-labelledby="mpTitle" aria-hidden={page === 'matches' ? 'false' : 'true'} data-lenis-prevent="">
        <header className="mp-head">
          <div className="wrap mp-bar">
            <a className="mp-back" id="mpBack" href={`/${cfg.locale}`} aria-label={t('mp.back')}>
              <Icon><path d="M15 18l-6-6 6-6" /></Icon>
            </a>
            <div className="mp-titles">
              <h1 id="mpTitle">{t('mp.title')}</h1>
              <span id="mpCount"></span>
            </div>
          </div>
          <div className="wrap mp-filters" role="search" aria-label={t('mp.filtersAria')}>
            <label className="mp-search">
              <Icon><circle cx="11" cy="11" r="7" /><path d="M21 21l-4.3-4.3" /></Icon>
              <input id="mpQ" type="search" placeholder={t('mp.search')} aria-label={t('mp.search')} autoComplete="off" />
            </label>
            <div className="mp-status" id="mpStatus" role="group"></div>
            <div className="mp-selects">
              <select id="mpSport" aria-label={t('mp.sport')}></select>
              <select id="mpCountry" aria-label={t('mp.country')}></select>
              <select id="mpLeague" aria-label={t('mp.league')}></select>
            </div>
          </div>
        </header>
        <div className="wrap mp-list" id="mpList"></div>
      </section>

      {/* ================= MATCH DETAILS — statistics, line-ups, timeline (engine.ts "Match details"; /match-api/detail) ================= */}
      <div className="md-wrap" id="mdSheet" role="dialog" aria-modal="true" aria-labelledby="mdTitle" aria-hidden="true" data-lenis-prevent="">
        <div className="md">
          <h2 id="mdTitle" className="sr-only">{t('md.open')}</h2>
          <button className="md-close" id="mdClose" type="button" aria-label={t('md.close')}>
            <Icon><path d="M18 6L6 18M6 6l12 12" /></Icon>
          </button>
          <div className="md-body" id="mdBody"></div>
        </div>
      </div>

      {/* ================= BIOGRAPHY (/<locale>/about) — a page over the site like All matches; engine.ts "Biography page" ================= */}
      {bio ? <BioPage bio={bio} open={page === 'about'} locale={cfg.locale} t={t} /> : null}

      <div className="toast" id="toast" role="status" aria-live="polite">
        <Icon>
          <circle cx="12" cy="12" r="9" />
          <path d="M12 8v5M12 16h.01" />
        </Icon>
        <span id="toastText"></span>
      </div>
    </>
  )
}


/* ---------- Biography page (content from the back office → Biography; see src/site/bio-data.ts) ---------- */
const CONTACT_ICON: Record<string, React.ReactNode> = {
  email: <><rect x="3" y="5" width="18" height="14" rx="2" /><path d="M3 7l9 6 9-6" /></>,
  telegram: <path d="M21 4L3 11l6 2 2 6 3-4 5 4 2-15zM9 13l9-6" />,
  phone: <path d="M5 4h4l2 5-3 2a11 11 0 0 0 5 5l2-3 5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z" />,
  whatsapp: <path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z" />,
  website: <><circle cx="12" cy="12" r="9" /><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18" /></>,
}

/** text lines: "- " lines become bullet lists, the others paragraphs (consecutive bullets share one list) */
function BioLines({ lines }: { lines: BioLine[] }) {
  const blocks: (string | string[])[] = []
  for (const l of lines) {
    const last = blocks[blocks.length - 1]
    if (l.bullet) { if (Array.isArray(last)) last.push(l.text); else blocks.push([l.text]) }
    else blocks.push(l.text)
  }
  return <>{blocks.map((b, i) => (Array.isArray(b) ? <ul key={i} className="bio-bullets">{b.map((x, j) => <li key={j}>{x}</li>)}</ul> : <p key={i}>{b}</p>))}</>
}

function BioSectionBody({ s, bio }: { s: BioSection; bio: BioView }) {
  switch (s.layout) {
    case 'timeline':
      return <ol className="bio-timeline">{s.items.map((i, k) => <li key={k}><b>{i.title}</b>{i.meta ? <span className="bio-meta">{i.meta}</span> : null}<BioLines lines={i.lines} /></li>)}</ol>
    case 'cards':
      return <div className="bio-cards">{s.items.map((i, k) => <article key={k} className="bio-card">{i.title ? <h3>{i.title}</h3> : null}{i.meta ? <span className="bio-meta">{i.meta}</span> : null}<BioLines lines={i.lines} /></article>)}</div>
    case 'chips':
      return <ul className="bio-chips">{s.items.map((i, k) => <li key={k}>{i.title || i.meta}</li>)}</ul>
    case 'list':
      return <dl className="bio-list">{s.items.map((i, k) => <div key={k}><dt>{i.title}</dt><dd>{i.meta}{i.lines.length ? <BioLines lines={i.lines} /> : null}</dd></div>)}</dl>
    case 'quotes':
      return <div className="bio-quotes">{s.items.map((i, k) => <blockquote key={k}><p>{i.title}</p>{i.meta ? <cite>{i.meta}</cite> : null}</blockquote>)}</div>
    case 'gallery':
      return <div className="bio-gallery">{bio.photos.map((p, k) => <figure key={k}><img src={p.url} alt={p.caption || bio.name} width={p.w || undefined} height={p.h || undefined} loading="lazy" decoding="async" />{p.caption ? <figcaption>{p.caption}</figcaption> : null}</figure>)}</div>
    case 'contact':
      return (
        <ul className="bio-contacts">
          {bio.contacts.map((c, k) => {
            const inner = <><span className="ic"><Icon>{CONTACT_ICON[c.kind] || CONTACT_ICON.website}</Icon></span><span className="bio-cl"><small>{c.label || c.kind}</small><b>{c.value}</b></span></>
            return <li key={k}>{c.href ? <a href={c.href} {...(/^https:/.test(c.href) ? { target: '_blank', rel: 'noopener' } : {})}>{inner}</a> : <div>{inner}</div>}</li>
          })}
        </ul>
      )
    default:   // text: items as a checklist
      return s.items.length ? <ul className="bio-check">{s.items.map((i, k) => <li key={k}><Icon><path d="M5 12l5 5L20 7" /></Icon><span>{i.title}{i.meta ? <small> · {i.meta}</small> : null}</span></li>)}</ul> : null
  }
}

function BioPage({ bio, open, locale, t }: { bio: BioView; open: boolean; locale: string; t: (k: string) => string }) {
  const initials = (bio.name || bio.fullName).split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0]).join('').toUpperCase()
  return (
    <section className={'mp bio' + (open ? ' open' : '')} id="bio" aria-labelledby="bioName" aria-hidden={open ? 'false' : 'true'} data-lenis-prevent="">
      <header className="mp-head">
        <div className="wrap mp-bar">
          <a className="mp-back" id="bioBack" href={`/${locale}`} aria-label={t('mp.back')}>
            <Icon><path d="M15 18l-6-6 6-6" /></Icon>
          </a>
          <span className="bio-headname">{bio.name || bio.fullName}</span>
        </div>
        {bio.sections.length > 1 ? (
          <nav className="wrap bio-toc" aria-label={t('bio.tocAria')}>
            {bio.sections.map((s) => <a key={s.slug} href={'#bio-' + s.slug}>{s.title || s.slug}</a>)}
          </nav>
        ) : null}
      </header>
      <div className="wrap bio-body">
        <div className="bio-hero">
          <div className="bio-photo">
            {bio.photo ? <img src={bio.photo.url} alt={bio.name || bio.fullName} width={bio.photo.w || undefined} height={bio.photo.h || undefined} /> : <span aria-hidden="true">{initials}</span>}
          </div>
          <div className="bio-id">
            {bio.fullName && bio.fullName !== bio.name ? <span className="eyebrow">{bio.fullName}</span> : null}
            <h1 id="bioName" className="big">{bio.name || bio.fullName}</h1>
            {bio.headline ? <p className="bio-headline">{bio.headline}</p> : null}
            {bio.intro.map((p, i) => <p key={i} className="bio-intro">{p}</p>)}
            {bio.facts.length ? (
              <dl className="bio-facts">{bio.facts.map((f, i) => <div key={i}><dt>{f.label}</dt><dd>{f.value}</dd></div>)}</dl>
            ) : null}
          </div>
        </div>
        {bio.sections.map((s) => (
          <section key={s.slug} id={'bio-' + s.slug} className={'bio-sec is-' + s.layout} aria-labelledby={'bio-h-' + s.slug}>
            {s.title ? <h2 id={'bio-h-' + s.slug} className="big">{s.title}</h2> : null}
            {s.paras.map((p, i) => <p key={i} className="bio-p">{p}</p>)}
            <BioSectionBody s={s} bio={bio} />
          </section>
        ))}
      </div>
    </section>
  )
}
