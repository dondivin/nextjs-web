/*
 * The Navy chat theme of the mobile app, editable in the back office (Chat theme page). The other chat themes are made by
 * the design (design/mobile/tokens.json → chat_themes) and stay as they are.
 *
 * Stored in chat-settings.chatTheme (JSON): only the values that differ from the defaults below (= the design's Navy).
 * navyTheme() turns them into the whole palette the app draws with, and makes sure everything can be read whatever was
 * picked. The app gets it as `theme` of GET /chat-api/config and only draws it (OcChatTheme.team); the back office's
 * preview (components/chat-theme-preview.tsx) draws the same palette.
 */

export type ThemeField =
  | { key: string; label: string; type: 'color'; def: string; hint?: string }
  | { key: string; label: string; type: 'select'; def: string; options: { value: string; label: string }[]; hint?: string }

export type ThemeSection = { id: string; title: string; description: string; fields: ThemeField[] }
export type ThemeValues = Record<string, string>

const c = (key: string, label: string, def: string, hint?: string): ThemeField => ({ key, label, type: 'color', def, hint })
const pick = (key: string, label: string, def: string, options: [string, string][], hint?: string): ThemeField => ({ key, label, type: 'select', def, options: options.map(([value, label]) => ({ value, label })), hint })

// (the keys are the ones of the old website's theme: what the team saved before keeps its meaning)
export const THEME: ThemeSection[] = [
  {
    id: 'page', title: 'Page', description: 'Behind and around the messages. A light background makes the whole theme light.',
    fields: [
      c('--c-wall', 'Background', '#0A2140'), c('--c-head-bg', 'Top of the page', '#14385F', 'Fades into the background'),
      c('--c-dock-bg', 'Cards, menus and message bar', '#0D2747'), c('--c-field', 'Fields', '#14385F', 'Where a message is written'),
      c('--c-in-text', 'Text', '#F2F7FF', 'Names, messages of others, icons'), c('--c-head-mute', 'Secondary text', '#A9BDD8', 'Times, member counts, hints'),
      c('--c-border', 'Lines', 'rgba(214,230,255,.12)'),
      pick('--c-wall-img', 'Pattern', 'dots', [['dots', 'Dots'], ['stripes', 'Stripes'], ['doodle', 'Drawings'], ['none', 'None']], 'Members who picked a wallpaper of their own keep it'),
    ],
  },
  {
    id: 'brand', title: 'Buttons and links', description: 'The send button, links, reply names and everything that is selected.',
    fields: [c('--c-accent', 'Accent', '#7CC242'), c('--c-accent-ink', 'Icon or text on accent', '#0D2747'), c('--c-danger', 'Delete and errors', '#FF9A91')],
  },
  {
    id: 'bubbles', title: 'Messages', description: 'The bubbles.',
    fields: [
      c('--c-in', 'Their messages', '#14385F'), c('--c-out', 'My messages', '#1860C6'),
      c('--c-out-text', 'My text', '#FFFFFF'), c('--c-meta-out', 'Time on my messages', '#DCE8FB'), c('--c-tick-read', 'Ticks when read', '#8CF7BA'),
      pick('--bubble', 'Shape', 'rounded', [['rounded', 'Rounded'], ['classic', 'Classic (point at the top)'], ['curl', 'Curl (tail at the bottom)'], ['pill', 'Pill'], ['card', 'Card'], ['outline', 'Outline'], ['comic', 'Comic'], ['leaf', 'Leaf'], ['soft', 'Soft'], ['square', 'Square'], ['lines', 'Lines (no bubbles)']], 'Members who picked a shape of their own keep it'),
    ],
  },
]

export const THEME_FIELDS: ThemeField[] = THEME.flatMap((s) => s.fields)

// a colour: #rgb(a) / #rrggbb(aa), rgb()/rgba()/hsl()/hsla() with plain numbers, or transparent
const COLOR = /^(#[0-9a-f]{3,4}|#[0-9a-f]{6}|#[0-9a-f]{8}|(rgba?|hsla?)\(\s*[\d.]+%?\s*,\s*[\d.]+%?\s*,\s*[\d.]+%?\s*(,\s*[\d.]+%?\s*)?\)|transparent)$/i

export const isThemeColor = (v: string) => COLOR.test(v.trim())

/** One value checked against its field (null when it isn't valid). */
function cleanValue(f: ThemeField, v: unknown): string | null {
  if (f.type === 'select') return f.options.some((o) => o.value === v) ? (v as string) : null
  const s = String(v ?? '').trim()
  return COLOR.test(s) ? s : null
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
  return Object.fromEntries(THEME_FIELDS.map((f) => [f.key, s[f.key] ?? f.def]))
}

/* ---------- the palette ---------- */

type Rgb = [number, number, number]
const WHITE: Rgb = [255, 255, 255], BLACK: Rgb = [0, 0, 0]

/** any colour isThemeColor accepts → red, green, blue (0–255) and opacity (0–1) */
export function parseColor(v: string): [...Rgb, number] {
  const s = v.trim().toLowerCase()
  if (s === 'transparent') return [0, 0, 0, 0]
  if (s[0] === '#') {
    const h = s.length < 6 ? [...s.slice(1)].map((x) => x + x).join('') : s.slice(1)
    const n = (i: number) => parseInt(h.slice(i, i + 2), 16)
    return [n(0), n(2), n(4), h.length > 6 ? n(6) / 255 : 1]
  }
  const p = s.slice(s.indexOf('(') + 1, -1).split(',').map((x) => x.trim())
  const num = (x: string, whole: number) => (x.endsWith('%') ? (parseFloat(x) / 100) * whole : parseFloat(x)) || 0
  const cap = (n: number, max: number) => Math.min(max, Math.max(0, n))
  const a = p[3] === undefined ? 1 : cap(num(p[3], 1), 1)
  if (s.startsWith('rgb')) return [cap(num(p[0], 255), 255), cap(num(p[1], 255), 255), cap(num(p[2], 255), 255), a]
  const hue = num(p[0], 360) % 360, sat = cap(parseFloat(p[1]) / 100, 1), light = cap(parseFloat(p[2]) / 100, 1), m = sat * Math.min(light, 1 - light)
  const ch = (n: number) => { const k = (n + hue / 30) % 12; return 255 * (light - m * Math.max(-1, Math.min(k - 3, 9 - k, 1))) }
  return [ch(0), ch(8), ch(4), a]
}

const mix = (a: Rgb, b: Rgb, t: number) => a.map((x, i) => Math.round(x + (b[i] - x) * t)) as Rgb   // from a to b
const hex = (rgb: Rgb, alpha = 1) => '#' + [...rgb, ...(alpha < 1 ? [alpha * 255] : [])].map((n) => Math.round(n).toString(16).padStart(2, '0')).join('').toUpperCase()
const light = (rgb: Rgb) => { const [r, g, b] = rgb.map((n) => { const x = n / 255; return x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4 }); return 0.2126 * r + 0.7152 * g + 0.0722 * b }
const contrast = (a: Rgb, b: Rgb) => { const x = light(a), y = light(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }
const best = (on: Rgb) => (contrast(WHITE, on) >= contrast(BLACK, on) ? WHITE : BLACK)

/** the same colour, lighter or darker (`l` 0 to 1). A pale colour keeps little colour when it goes dark: near-white doesn't turn red. */
function shade(rgb: Rgb, l: number): Rgb {
  const [r, g, b] = rgb, max = Math.max(r, g, b), min = Math.min(r, g, b), c = (max - min) / 255, sum = (max + min) / 255
  const h = !c ? 0 : max === r ? ((g - b) / 255 / c + 6) % 6 : max === g ? (b - r) / 255 / c + 2 : (r - g) / 255 / c + 4
  const s = !c ? 0 : Math.min(c / (1 - Math.abs(sum - 1)), c * 2.2, 1)
  return parseColor(`hsl(${h * 60},${s * 100}%,${l * 100}%)`).slice(0, 3).map(Math.round) as Rgb
}

export type NavyTheme = {
  /** what the app gets: the design's colour tokens (docs/MOBILE-APP-DESIGN.md §4.1), `dark`, the bubbles and the wallpaper */
  theme: Record<string, string | boolean>
  /** the fields whose colour had to be moved to be readable */
  moved: string[]
}

/** The whole Navy palette from the team's values. A colour stays as picked when it can be read (4.5 to 1), else the
 *  same colour goes darker (on a light theme) or lighter just as far as it takes; a surface becomes a tint of the background. */
export function navyTheme(stored: unknown): NavyTheme {
  const v = themeValues(stored), moved: string[] = []
  const def = (key: string) => parseColor(THEME_FIELDS.find((f) => f.key === key)!.def)
  /** see-through colours are laid on what is behind them */
  const solid = (key: string, on: Rgb): Rgb => { const [r, g, b, a] = parseColor(v[key]); return mix(on, [r, g, b], a) }
  /** a text or icon colour, readable on all of `on` (which `pole`, white or black, always is). `far`: how readable once it moves */
  const readable = (key: string, on: Rgb[], pole: Rgb, min = 4.5, far = min): Rgb => {
    const from = solid(key, on[0]), ok = (x: Rgb, need: number) => on.every((s) => contrast(x, s) >= need)
    if (ok(from, min)) return from
    moved.push(key)
    const l = (Math.max(...from) + Math.min(...from)) / 510, end = pole === WHITE ? 1 : 0
    for (let t = 1; t < 25; t++) { const x = shade(from, l + (end - l) * (t / 25)); if (ok(x, far)) return x }
    return pole
  }

  const ground = solid('--c-wall', def('--c-wall').slice(0, 3) as Rgb), pole = best(ground), dark = pole === WHITE
  // text that has to move goes well past the minimum: the cards and bubbles need room to differ from the background
  const ink = readable('--c-in-text', [ground], pole, 4.5, Math.max(4.5, Math.min(10, contrast(pole, ground) * 0.85)))
  const surface = (key: string): Rgb => {
    const from = solid(key, ground), ok = (x: Rgb) => best(x) === pole && contrast(ink, x) >= 4.5
    if (ok(from)) return from
    moved.push(key)
    return [0.1, 0.05].map((t) => mix(ground, from, t)).find(ok) ?? ground
  }
  const wash = surface('--c-head-bg'), card = surface('--c-dock-bg'), soft = surface('--c-field'), theirs = surface('--c-in')
  const pages = [ground, wash, card, soft, theirs]
  const quiet = readable('--c-head-mute', pages, pole), action = readable('--c-accent', pages, pole), onAction = best(action)
  const mine = solid('--c-out', ground), onMine = best(mine)
  const [lr, lg, lb, la] = parseColor(v['--c-border'])
  return {
    theme: {
      dark,
      '--g': hex(ground), '--w': hex(wash), '--c': hex(card), '--c2': hex(soft), '--i': hex(ink), '--i2': hex(quiet),
      '--a': hex(action), '--oa': hex(readable('--c-accent-ink', [action], onAction)),
      '--ln': hex([lr, lg, lb], la), '--off': hex(mix(card, ink, 0.3)),
      '--bad': hex(readable('--c-danger', [ground, card], pole)),
      '--ok': hex(action),
      '--mb': hex(mine), '--mt': hex(readable('--c-out-text', [mine], onMine)), '--mm': hex(readable('--c-meta-out', [mine], onMine)),
      '--tb': hex(theirs), '--dk': hex(card, 0.88), '--tk': hex(readable('--c-tick-read', [mine], onMine, 3)),
      bubble: v['--bubble'], wallpaper: v['--c-wall-img'] === 'none' ? 'plain' : v['--c-wall-img'],
    },
    moved,
  }
}
