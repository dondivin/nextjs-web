// The Navy chat theme from the back office's colours: the design's own by default, and readable whatever was picked.
import { readFileSync } from 'fs'
import { describe, expect, it } from 'vitest'
import { cleanTheme, navyTheme, parseColor, THEME_FIELDS } from '@/chat/theme'

const lum = (h: string) => { const [r, g, b] = parseColor(h).slice(0, 3).map((n) => { const x = n / 255; return x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4 }); return 0.2126 * r + 0.7152 * g + 0.0722 * b }
const contrast = (a: string, b: string) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }

function readable(theme: Record<string, string | boolean>, why: string) {
  const t = theme as Record<string, string>, pages = ['--g', '--w', '--c', '--c2', '--tb']
  const need: [string, string[], number][] = [['--i', pages, 4.5], ['--i2', pages, 4.5], ['--a', pages, 4.5], ['--bad', ['--g', '--c'], 4.5], ['--oa', ['--a'], 4.5], ['--mt', ['--mb'], 4.5], ['--mm', ['--mb'], 4.5], ['--tk', ['--mb'], 3]]
  for (const [ink, on, min] of need) for (const s of on) expect(contrast(t[ink], t[s]), `${ink} on ${s}: ${why}`).toBeGreaterThanOrEqual(min)
}

describe('the Navy chat theme', () => {
  it('is the design\'s own when nothing was changed, and nothing had to be moved', () => {
    const design = JSON.parse(readFileSync('../../design/mobile/tokens.json', 'utf8')).chat_themes.navy
    const { theme, moved } = navyTheme(null)
    const same = (v: string) => { const [r, g, b, a] = parseColor(v); return [r, g, b, Math.round(a * 255)] }
    for (const [token, v] of Object.entries(design.values as Record<string, string>)) expect(same(theme[token] as string), token).toEqual(same(v))
    expect([theme.dark, theme.bubble, theme.wallpaper, moved]).toEqual([true, design.bubble, design.wallpaper, []])
  })

  it('takes the team\'s colours; a light background makes it a light theme', () => {
    const { theme, moved } = navyTheme({ '--c-wall': '#FFF8F0', '--c-head-bg': '#FFE9D6', '--c-dock-bg': '#FFFFFF', '--c-field': '#F3EAE0', '--c-in': '#FFFFFF', '--c-in-text': '#2A1A10', '--c-head-mute': '#6A5648', '--c-accent': '#A33B00', '--c-accent-ink': '#FFFFFF', '--c-out': 'hsl(20,100%,32%)', '--c-danger': '#B00020', '--bubble': 'curl', '--c-wall-img': 'none' })
    expect(moved).toEqual([])
    expect(theme).toMatchObject({ dark: false, '--g': '#FFF8F0', '--a': '#A33B00', '--mb': '#A33600', bubble: 'curl', wallpaper: 'plain' })
    readable(theme, 'light')
  })

  it('can always be read, whatever was picked, and says which colours were moved', () => {
    expect(navyTheme({ '--c-out': '#FFFFFF' }).moved).toEqual(expect.arrayContaining(['--c-out-text', '--c-meta-out']))
    let seed = 7
    const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647
    const forms = [() => '#' + Array.from({ length: 3 }, () => Math.floor(rnd() * 256).toString(16).padStart(2, '0')).join(''), () => '#fff', () => '#000', () => 'transparent', () => `rgba(${Math.floor(rnd() * 256)},10,200,${rnd().toFixed(2)})`, () => `hsl(${Math.floor(rnd() * 360)},80%,${Math.floor(rnd() * 100)}%)`]
    for (let i = 0; i < 3000; i++) {
      const picked = Object.fromEntries(THEME_FIELDS.filter((f) => f.type === 'color' && rnd() < 0.6).map((f) => [f.key, forms[Math.floor(rnd() * forms.length)]()]))
      const { theme } = navyTheme(picked)
      for (const [k, x] of Object.entries(theme)) if (k.startsWith('--')) expect(x, JSON.stringify(picked)).toMatch(/^#[0-9A-F]{6}([0-9A-F]{2})?$/)
      readable(theme, JSON.stringify(picked))
    }
  })

  it('moves a colour to a darker or lighter one of its own kind, never to grey', () => {
    const { theme, moved } = navyTheme({ '--c-wall': '#FFF3E6', '--c-accent': '#FFC38A' }) // the rest is still Navy's
    expect(moved).toEqual(expect.arrayContaining(['--c-accent', '--c-danger', '--c-dock-bg', '--c-in-text']))
    for (const k of ['--a', '--bad']) { const [r, g, b] = parseColor(theme[k] as string); expect(r - Math.max(g, b), k).toBeGreaterThan(60) }
    expect(contrast(theme['--i'] as string, theme['--g'] as string)).toBeGreaterThan(9)
    expect(theme['--c']).not.toBe(theme['--g'])
    readable(theme, 'half changed')
  })

  it('keeps only valid changes; the old website\'s sizes and fonts are dropped', () => {
    expect(cleanTheme({ '--c-out': '#123456', '--c-accent': '#7CC242', '--c-in': 'url(x)', '--fs-msg': 18, '--font-chat': 'serif', '--c-wall-img': 'grid', '--bubble': 'leaf' })).toEqual({ '--c-out': '#123456', '--bubble': 'leaf' })
  })
})
