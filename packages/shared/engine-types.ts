import type { HeroMotion } from './hero-motion'
export type PartnerColors = {
  night: string; navy: string; navy2: string; panel: string; blue: string; sky: string; cta: string
  ink: string; odds: string; oddBg: string; tint: string; deep: string; mute: string; nav: string
}
export type EnginePartner = {
  id: string; name: string; c: PartnerColors
  promo?: string; bonus?: string; payments?: string; signupUrl?: string; termsUrl?: string
  hero?: HeroPicture | null // this partner's first-screen picture (none = no picture)
  motion?: HeroMotion // how the picture changes when the site switches to this partner
}
export type HeroPicture = { url: string; w: number; h: number }
export type EngineMatch = {
  id: string; sport: string; league?: string; home: string; away: string
  status: 'upcoming' | 'live' | 'ft'; minute?: number | null; hs?: number | null; as?: number | null
  o1?: number | null; ox?: number | null; o2?: number | null; startsAt?: string | null
  hl?: string; al?: string // team logos (API-Football)
  co?: string // country, ll: competition logo (All matches page)
  ll?: string
  ph?: string // API-Football period code: HT, ET, P… (the board shows "Half time" for HT)
  dt?: 1 // an API-Football match: "Match stats" (statistics, line-ups; fetched when opened)
  p1?: number | null; px?: number | null; p2?: number | null // odds before kick-off (kept after it starts)
}
export type EngineRule = { icon: string; title: string; body: string }
export type EngineConfig = {
  locale: string
  strings: Record<string, string>
  partners: EnginePartner[]
  defaultPartner?: string
  matches: EngineMatch[]
  siteName: string
  agentName?: string
  chat: { slowSeconds: number; maxLength: number; bannedWords: string[]; rules: EngineRule[]; loungeTeamOnly?: boolean; voiceMax?: number; loungeMedia?: { view: string; save: boolean }; pushKey?: string | null; pmPictures?: boolean; pmVoice?: boolean; pmForward?: boolean }
  apiBase: string
  /** the back office's origin (the API server), allowed to drive the chat-theme preview frame */
  adminOrigin?: string
  stickers?: { name: string; url: string }[]   // our own stickers for the photo editor
  wallpapers?: { id: string; name: string; url: string; mode: 'cover' | 'tile'; dim: number }[]   // chat wallpapers (back office → Wallpapers)
}
