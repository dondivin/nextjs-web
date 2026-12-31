/*
 * The shapes the API sends to the website (GET /site-api/*) and the website draws. Shared by both apps: change a shape
 * here and the type-check shows every place on both sides that must follow.
 */
import type { Brand } from './brand'
import type { EngineConfig } from './engine-types'

export type Language = { code: string; name: string; nativeName: string; dir: 'ltr' | 'rtl'; isDefault: boolean; iconUrl: string | null }

/* the owner's biography page (/<locale>/about), one language, ready to render */
export type BioLine = { bullet: boolean; text: string }
export type BioItem = { title: string; meta: string; lines: BioLine[] }
export type BioSection = { slug: string; layout: string; title: string; paras: string[]; items: BioItem[] }
export type BioPhoto = { url: string; w: number; h: number; caption: string }
export type BioContact = { kind: string; label: string; value: string; href: string | null }
export type BioView = {
  name: string; fullName: string; photo: BioPhoto | null; headline: string; intro: string[]
  facts: { label: string; value: string }[]; sections: BioSection[]; photos: BioPhoto[]; contacts: BioContact[]
}


/** The first partner's texts, written into the page before the script starts. */
export type SiteInitial = { bookmaker: string; promo: string; bonus: string; payments: string; signupUrl: string; termsUrl: string }
/** who runs TalkBie, for the privacy policy (Site settings; empty until the team fills it in) */
export type SiteLegal = { name: string; address: string; email: string }
export type SiteExtras = { helpline: string; company: string; year: number; legal?: SiteLegal }

/** GET /site-api/site?locale=xx: everything one language's page needs. */
export type SitePayload = {
  cfg: EngineConfig
  initial: SiteInitial
  extras: SiteExtras
  languages: Language[]
  language: Language
  defaultLocale: string
  /** the mobile app's Navy chat theme, in the back office's colours (apps/api/src/chat/theme.ts) */
  chatTheme: Record<string, string | boolean>
  brand: Brand
  bio: BioView | null
  seoDescription: string
}

/** What a group's invite link leads to: shown on the website's invite page and in link previews. How many are in it, never who. */
export type RoomCard = {
  name: string
  description: string
  rules: string
  kind: 'group' | 'channel'
  members: number
  gradient: string | null
  e2ee: boolean
  image: { url: string; width: number; height: number } | null
}
