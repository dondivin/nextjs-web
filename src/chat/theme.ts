/*
 * The default chat theme (OddsClub), editable in the back office (Chat theme page). Other themes (WhatsApp, Telegram…) stay
 * as they are in site.css.
 *
 * Stored in chat-settings.chatTheme (JSON): only the values that differ from the defaults below. The site turns them into
 * one <style> rule for [data-ct="oddsclub"] (themeCss), which wins over the built-in values in site.css. Every value is
 * checked here (colours, numbers in range, choices from a list), so nothing else can reach the page's CSS.
 *
 * Shared by the site (render-site.tsx), the back office editor (views/chat-theme.tsx) and its save action.
 */

export type ThemeField =
  | { key: string; label: string; type: 'color'; def: string; hint?: string }
  | { key: string; label: string; type: 'px'; def: number; min: number; max: number; step?: number; hint?: string }
  | { key: string; label: string; type: 'pct'; def: number; min: number; max: number; hint?: string }
  | { key: string; label: string; type: 'num'; def: number; min: number; max: number; step: number; hint?: string }
  | { key: string; label: string; type: 'select'; def: string; options: { value: string; label: string; css: string }[]; hint?: string }
  | { key: string; label: string; type: 'toggle'; def: boolean; on: string; off: string; hint?: string }

export type ThemeSection = { id: string; title: string; description: string; fields: ThemeField[] }
export type ThemeValues = Record<string, string | number | boolean>

const c = (key: string, label: string, def: string, hint?: string): ThemeField => ({ key, label, type: 'color', def, hint })
const px = (key: string, label: string, def: number, min: number, max: number, hint?: string, step?: number): ThemeField => ({ key, label, type: 'px', def, min, max, hint, step })

const FONTS = [
  { value: 'manrope', label: 'Manrope (default)', css: 'Manrope,"Segoe UI",system-ui,sans-serif' },
  { value: 'system', label: 'Phone / computer font', css: '-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif' },
  { value: 'serif', label: 'Serif', css: 'Georgia,"Times New Roman",serif' },
  { value: 'mono', label: 'Monospace', css: '"JetBrains Mono",ui-monospace,Menlo,monospace' },
]

export const THEME: ThemeSection[] = [
  {
    id: 'brand', title: 'Brand colours', description: 'Buttons, links, unread counts and the send button.',
    fields: [
      c('--c-accent', 'Accent', '#7CC242', 'Links, quotes, small highlights'), c('--c-accent-ink', 'Text on accent', '#0D2747'),
      c('--c-send', 'Send button', '#7CC242'), c('--c-send-ink', 'Send icon', '#0D2747'),
      c('--c-unread', 'Unread count', '#7CC242'), c('--c-unread-ink', 'Unread count text', '#0D2747'),
      c('--c-danger', 'Danger (delete, errors)', '#FF8A80'),
    ],
  },
  {
    id: 'list', title: 'Chat list', description: 'The left column with the rooms and conversations.',
    fields: [
      c('--c-app', 'Page background', '#081A30'), c('--c-side', 'List background', '#0D2747'),
      c('--c-side-text', 'List text', '#F2F7FF'), c('--c-side-mute', 'List secondary text', '#9DB3CF'),
      c('--c-active', 'Selected room', '#1F6FE0'), c('--c-active-text', 'Selected room text', '#FFFFFF'),
      c('--c-search', 'Search field', '#081A30'), c('--c-border', 'Lines between areas', 'rgba(214,230,255,.12)'),
      c('--c-seg-bg', 'Tabs background', '#081A30'), c('--c-seg-pill', 'Selected tab', '#F2F7FF'), c('--c-seg-text', 'Tabs text', '#9DB3CF'), c('--c-seg-on', 'Selected tab text', '#081A30'),
    ],
  },
  {
    id: 'header', title: 'Header & pinned bar', description: 'The bar above a conversation and the pinned house rules.',
    fields: [
      c('--c-head-bg', 'Header background', '#0D2747'), c('--c-head-text', 'Header text', '#F2F7FF'), c('--c-head-mute', 'Header secondary text', '#9DB3CF'),
      c('--c-pin-bg', 'Pinned bar', '#0A2140'), c('--c-pin-text', 'Pinned bar text', '#C9D9F0'), c('--c-pin-accent', 'Pinned bar icon', '#7CC242'),
    ],
  },
  {
    id: 'bubbles', title: 'Bubbles', description: 'Messages: colours, shape and shadow.',
    fields: [
      c('--c-in', 'Their messages', '#14385F'), c('--c-in-text', 'Their text', '#F2F7FF'), c('--c-meta-in', 'Their time', 'rgba(242,247,255,.6)'),
      c('--c-out', 'My messages', '#1F6FE0'), c('--c-out-text', 'My text', '#FFFFFF'), c('--c-meta-out', 'My time', 'rgba(255,255,255,.78)'),
      c('--c-tick-dim', 'Ticks (sent)', 'rgba(255,255,255,.62)'), c('--c-tick-read', 'Ticks (seen)', '#7CF5B0'),
      c('--c-quote-bar', 'Reply bar', '#7CC242'), c('--c-quote-name', 'Reply name', '#7CC242'), c('--c-quote-bg', 'Reply background', 'rgba(0,0,0,.2)'),
      px('--r-bubble', 'Corner roundness', 18, 0, 28), px('--r-group', 'Corner between grouped messages', 6, 0, 28),
      { key: '--shadow-bubble', label: 'Shadow', type: 'select', def: 'soft', options: [
        { value: 'none', label: 'None', css: 'none' }, { value: 'soft', label: 'Soft', css: '0 1px 1px rgba(0,0,0,.25)' },
        { value: 'medium', label: 'Medium', css: '0 2px 6px rgba(0,0,0,.28)' }, { value: 'strong', label: 'Strong', css: '0 6px 16px rgba(0,0,0,.35)' },
      ] },
      { key: '--bubble-max', label: 'Bubble width (max)', type: 'pct', def: 78, min: 50, max: 95, hint: 'Of the conversation width' },
      { key: '--bubble-pad', label: 'Space inside a bubble', type: 'select', def: 'normal', options: [
        { value: 'tight', label: 'Tight', css: '4px 8px 5px' }, { value: 'normal', label: 'Normal', css: '6px 9px 7px' }, { value: 'roomy', label: 'Roomy', css: '9px 13px 10px' },
      ] },
      c('--c-react-bg', 'Reactions', '#0D2747'), c('--c-react-mine', 'My reaction', 'rgba(124,194,66,.28)'), c('--c-react-border', 'Reactions border', 'rgba(214,230,255,.15)'),
    ],
  },
  {
    id: 'text', title: 'Text', description: 'Fonts and text sizes.',
    fields: [
      { key: '--font-chat', label: 'Font', type: 'select', def: 'manrope', options: FONTS },
      { key: '--font-title', label: 'Title font', type: 'select', def: 'anton', options: [
        { value: 'anton', label: 'Anton (default)', css: 'Anton,Impact,sans-serif' }, { value: 'chat', label: 'Same as the text', css: 'var(--font-chat)' }, ...FONTS.slice(1),
      ] },
      { key: '--title-tf', label: 'Title letters', type: 'select', def: 'upper', options: [{ value: 'upper', label: 'CAPITALS', css: 'uppercase' }, { value: 'none', label: 'As written', css: 'none' }] },
      { key: '--title-weight', label: 'Title weight', type: 'select', def: '400', options: [{ value: '400', label: 'Regular (right for Anton)', css: '400' }, { value: '600', label: 'Semi-bold', css: '600' }, { value: '800', label: 'Bold', css: '800' }] },
      px('--title-size', 'Title size', 21, 14, 32),
      px('--fs-msg', 'Message text', 14.5, 12, 20, undefined, 0.5), { key: '--lh-msg', label: 'Line spacing', type: 'num', def: 1.4, min: 1.1, max: 1.8, step: 0.05 },
      px('--fs-name', 'Names in groups', 13, 10, 18, undefined, 0.5), px('--fs-meta', 'Time and ticks', 11, 9, 15, undefined, 0.5),
      px('--fs-room', 'Room names in the list', 15, 12, 20, undefined, 0.5), px('--fs-last', 'Last message in the list', 14, 11, 18, undefined, 0.5),
      px('--fs-head', 'Conversation title', 16, 13, 22, undefined, 0.5),
    ],
  },
  {
    id: 'wall', title: 'Wallpaper', description: 'Behind the messages (members who picked a wallpaper of their own keep it).',
    fields: [
      c('--c-wall', 'Background', '#0A2140'),
      { key: '--c-wall-img', label: 'Pattern', type: 'select', def: 'dots', options: [
        { value: 'dots', label: 'Dots', css: 'radial-gradient(rgba(214,230,255,.05) 1.2px, transparent 1.4px)' },
        { value: 'dots-strong', label: 'Dots (stronger)', css: 'radial-gradient(rgba(214,230,255,.12) 1.4px, transparent 1.6px)' },
        { value: 'grid', label: 'Grid', css: 'linear-gradient(rgba(214,230,255,.05) 1px, transparent 1px), linear-gradient(90deg, rgba(214,230,255,.05) 1px, transparent 1px)' },
        { value: 'stripes', label: 'Pitch stripes', css: 'repeating-linear-gradient(90deg, rgba(255,255,255,.025) 0 48px, transparent 48px 96px)' },
        { value: 'none', label: 'None', css: 'none' },
      ] },
      px('--wall-size', 'Pattern size', 24, 8, 96),
      { key: '--ring-show', label: 'Centre circle', type: 'toggle', def: true, on: 'block', off: 'none', hint: 'The pitch circle behind the messages' },
      c('--c-day-bg', 'Date labels', '#0D2747'), c('--c-day-text', 'Date labels text', '#9DB3CF'),
    ],
  },
  {
    id: 'layout', title: 'Layout & density', description: 'How much fits on the screen.',
    fields: [
      { key: '--av-show', label: 'Avatars next to messages', type: 'toggle', def: true, on: 'block', off: 'none' },
      px('--av-size', 'Avatar size', 32, 24, 44),
      { key: '--name-show', label: 'Names above messages in groups', type: 'toggle', def: true, on: 'flex', off: 'none' },
      px('--row-gap', 'Space between grouped messages', 2, 0, 10), px('--group-gap', 'Space between people', 10, 2, 28),
      px('--side-w', 'Chat list width (computer)', 360, 280, 460),
      px('--r-field', 'Message field roundness', 24, 0, 28),
      c('--c-dock-bg', 'Message bar', '#0D2747'), c('--c-field', 'Message field', '#081A30'), c('--c-field-text', 'Message field text', '#F2F7FF'),
      c('--c-field-border', 'Message field border', 'rgba(214,230,255,.13)'), c('--c-placeholder', 'Message field hint', '#6C84A3'),
      c('--c-menu-bg', 'Menus', '#123460'), c('--c-menu-text', 'Menus text', '#F2F7FF'),
    ],
  },
]

export const THEME_FIELDS: ThemeField[] = THEME.flatMap((s) => s.fields)
const BY_KEY = new Map(THEME_FIELDS.map((f) => [f.key, f]))

// a colour: #rgb(a) / #rrggbb(aa), rgb()/rgba()/hsl()/hsla() with plain numbers, or transparent
const COLOR = /^(#[0-9a-f]{3,4}|#[0-9a-f]{6}|#[0-9a-f]{8}|(rgba?|hsla?)\(\s*[\d.]+%?\s*,\s*[\d.]+%?\s*,\s*[\d.]+%?\s*(,\s*[\d.]+%?\s*)?\)|transparent)$/i

export const isThemeColor = (v: string) => COLOR.test(v.trim())

/** One value checked against its field (null when it isn't valid). */
function cleanValue(f: ThemeField, v: unknown): string | number | boolean | null {
  switch (f.type) {
    case 'color': { const s = String(v ?? '').trim(); return COLOR.test(s) ? s : null }
    case 'px': case 'pct': case 'num': {
      const n = typeof v === 'number' ? v : Number(v)
      if (!Number.isFinite(n)) return null
      return Math.round(Math.min(f.max, Math.max(f.min, n)) * 100) / 100
    }
    case 'select': return f.options.some((o) => o.value === v) ? (v as string) : null
    case 'toggle': return typeof v === 'boolean' ? v : null
  }
}

/** The values sent by the editor, checked: unknown keys and invalid values dropped, defaults left out (stored = changes only). */
export function cleanTheme(raw: unknown): ThemeValues {
  const src = (raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : {}) as Record<string, unknown>
  const out: ThemeValues = {}
  for (const f of THEME_FIELDS) {
    if (!(f.key in src)) continue
    const v = cleanValue(f, src[f.key])
    if (v !== null && v !== f.def) out[f.key] = v
  }
  return out
}

/** Every field's value: the stored change, else the default (for the editor). */
export function themeValues(stored: unknown): ThemeValues {
  const s = cleanTheme(stored)
  return Object.fromEntries(THEME_FIELDS.map((f) => [f.key, f.key in s ? s[f.key] : f.def]))
}

/** The CSS of one value. */
function cssOf(f: ThemeField, v: string | number | boolean): string {
  switch (f.type) {
    case 'color': return String(v)
    case 'px': return v + 'px'
    case 'pct': return v + '%'
    case 'num': return String(v)
    case 'select': return f.options.find((o) => o.value === v)?.css || ''
    case 'toggle': return v ? f.on : f.off
  }
}

/** The CSS variables of the stored changes ("--name:value;" …), or '' when nothing changed. `all`: every field (the
 *  editor's live preview, which must also undo a change that is back to its default). */
export function themeVars(stored: unknown, all = false): string {
  const s = all ? themeValues(stored) : cleanTheme(stored)
  const out: string[] = []
  for (const k of Object.keys(s)) {
    const f = BY_KEY.get(k)!
    out.push(`${k}:${cssOf(f, s[k])}`)
    // the pattern size follows the pattern (the grid needs it twice)
    if (k === '--wall-size') out.push(`--c-wall-size:${s[k]}px ${s[k]}px`)
    // wider bubbles may also grow past the 560px cap on large screens (in proportion)
    if (k === '--bubble-max') out.push(`--bubble-max-px:${Math.round((560 * Number(s[k])) / 78)}px`)
  }
  return out.join(';')
}

/**
 * The <style> rule for the site: the changes on the OddsClub theme. [data-ct="oddsclub"][data-ct] is more specific than the
 * built-in [data-ct] / [data-ct="oddsclub"] rules in site.css, so the changes win wherever the theme is used.
 */
export function themeCss(stored: unknown, all = false): string {
  const vars = themeVars(stored, all)
  return vars ? `[data-ct="oddsclub"][data-ct]{${vars}}` : ''
}
