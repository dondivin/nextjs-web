import { ArrowLeft, CheckCheck, Mic, Phone, Plus, Smile, Video } from 'lucide-react'

// the app's drawings behind the messages (apps/mobile/lib/ui/widgets/common/oc_wallpaper.dart), one square that repeats
const DOODLES = '<circle cx="24" cy="26" r="9"/><path d="M20 26h8M24 22v8"/><path d="M70 14l4 8 9 1-7 6 2 9-8-5-8 5 2-9-7-6 9-1z"/><path d="M128 18h26a6 6 0 0 1 6 6v12a6 6 0 0 1-6 6h-16l-8 6v-6h-2a6 6 0 0 1-6-6V24a6 6 0 0 1 6-6z"/><circle cx="40" cy="92" r="12"/><path d="M40 80l5 8-3 9h-4l-3-9z"/><path d="M96 78c6-8 18-8 22 0s-4 16-11 22c-7-6-15-14-11-22z"/><path d="M150 86l10 10M160 86l-10 10"/><rect x="18" y="140" width="22" height="16" rx="3"/><path d="M18 146h22"/><path d="M80 150c8-10 16 10 24 0s16 10 24 0"/><circle cx="160" cy="148" r="6"/><path d="M154 148h-8M166 148h8"/><path d="M118 124l6-6M124 124l-6-6"/><circle cx="72" cy="120" r="6"/>'

// corners of each shape, theirs: top left, top right, bottom right, bottom left (mine: mirrored)
const CORNERS: Record<string, [number, number, number, number]> = {
  rounded: [20, 20, 20, 6], soft: [14, 14, 14, 14], pill: [24, 24, 24, 24], square: [6, 6, 6, 2], classic: [0, 8, 8, 8], curl: [18, 18, 18, 0],
  card: [2, 2, 2, 2], outline: [14, 14, 14, 14], comic: [16, 16, 16, 16], leaf: [3, 18, 3, 18], lines: [8, 8, 8, 8],
}

/** A phone with a chat in the Navy theme, drawn from the palette the app gets (navyTheme): colours, bubbles, pattern. */
export function ChatThemePreview({ theme }: { theme: Record<string, string | boolean> }) {
  const t = (k: string) => String(theme[k])
  const shape = t('bubble'), lines = shape === 'lines', wall = t('wallpaper')
  const pattern = wall === 'dots' ? { backgroundImage: `radial-gradient(${t('--i2')}38 1.6px, transparent 1.9px)`, backgroundSize: '22px 22px' }
    : wall === 'stripes' ? { backgroundImage: `repeating-linear-gradient(135deg, ${t('--a')}1A 0 9px, transparent 9px 20px)` }
      : wall === 'doodle' ? { backgroundImage: `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="180" height="180" fill="none" stroke="${t('--i')}" stroke-opacity="${theme.dark ? 0.09 : 0.14}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${DOODLES}</svg>`)}")` }
        : {}

  const bubble = (mine: boolean, who: string, text: React.ReactNode, time: string) => {
    const [tl, tr, br, bl] = CORNERS[shape] ?? CORNERS.rounded, fill = mine ? t('--mb') : t('--tb')
    const plain = lines || shape === 'outline', ink = mine && !plain ? t('--mt') : t('--i'), quiet = mine && !plain ? t('--mm') : t('--i2')
    const line = shape === 'comic' ? t('--i') : shape === 'card' ? t(mine ? '--mt' : '--i') + '73' : mine ? fill : t('--i') + '57'
    const tail = shape === 'classic' ? { top: 0, clipPath: mine ? 'polygon(0 0,100% 0,0 100%)' : 'polygon(0 0,100% 0,100% 100%)' }
      : shape === 'curl' ? { bottom: 0, clipPath: mine ? 'path("M0 0 C0 8 3 12 8 14 L0 14 Z")' : 'path("M8 0 C8 8 5 12 0 14 L8 14 Z")' } : null
    return (
      <div className={'relative max-w-[82%] px-3 py-1.5 ' + (mine && !lines ? 'self-end' : 'self-start')} style={{
        color: ink, borderRadius: (mine ? [tr, tl, bl, br] : [tl, tr, br, bl]).map((r) => r + 'px').join(' '),
        background: lines ? (wall === 'plain' ? 'transparent' : t('--c') + 'E6') : shape === 'outline' ? `color-mix(in srgb, ${fill} ${mine ? 30 : 14}%, ${t('--g')})` : fill,
        boxShadow: shape === 'comic' ? `${mine ? -3 : 3}px 3px 0 ${t('--i')}` : undefined,
        borderStyle: 'solid', borderColor: line, borderWidth: shape === 'outline' ? 1.5 : shape === 'comic' ? 2 : shape !== 'card' ? 0 : mine ? '0 4px 0 0' : '0 0 0 4px',
      }}>
        {tail && <span aria-hidden className="absolute h-3.5 w-2" style={{ background: fill, ...tail, [mine ? 'right' : 'left']: -7 }} />}
        {(lines || !mine) && <div className="text-xs font-bold" style={{ color: t('--a') }}>{who}</div>}
        <span className="text-[15px] leading-snug font-medium">{text}</span>
        <span className="ml-2 inline-flex items-center gap-0.5 align-bottom text-[11px]" style={{ color: quiet }}>{time}{mine && <CheckCheck className="size-3.5" style={{ color: plain ? t('--ok') : t('--tk') }} />}</span>
      </div>
    )
  }

  return (
    <div className="mx-auto flex h-[600px] w-full max-w-[330px] flex-col overflow-hidden rounded-[32px] border shadow-sm" style={{ background: t('--g'), color: t('--i') }} role="img" aria-label="A chat in the Navy theme">
      <div className="flex items-center gap-2.5 px-3 pt-5 pb-3" style={{ background: `linear-gradient(${t('--w')}, ${t('--g')})` }}>
        <ArrowLeft className="size-5" />
        <span className="grid size-9 place-items-center rounded-full text-sm font-bold" style={{ background: t('--a'), color: t('--oa') }}>DC</span>
        <div className="min-w-0 flex-1"><div className="truncate font-bold">Derby Night Crew</div><div className="text-xs" style={{ color: t('--i2') }}>7 members</div></div>
        <Video className="size-5" /><Phone className="size-5" />
      </div>
      <div className="flex min-h-0 flex-1 flex-col justify-end gap-2 px-4 py-3" style={pattern}>
        <span className="self-center rounded-full px-3 py-1 text-xs font-medium" style={{ background: t('--c'), color: t('--i2'), border: `1px solid ${t('--ln')}` }}>Today</span>
        {bubble(false, 'Jonas', <>Big match! <u style={{ color: t('--a') }}>talkbie.com</u></>, '20:05')}
        {bubble(true, 'You', 'I can take three people, we leave at noon', '20:14')}
        {bubble(false, 'Jonas', 'Perfect, keep me a seat', '20:15')}
        {bubble(true, 'You', 'Done!', '20:16')}
        <span className="flex w-fit items-center gap-1 self-end rounded-md px-2 py-0.5 text-xs font-medium" style={{ background: t('--c'), color: t('--bad') }}>Didn’t send · Tap to try again</span>
      </div>
      <div className="flex items-center gap-2 px-3 py-3" style={{ background: t('--c'), borderTop: `1px solid ${t('--ln')}` }}>
        <Plus className="size-5" />
        <span className="flex h-10 flex-1 items-center justify-between rounded-full px-4 text-sm" style={{ background: t('--c2'), color: t('--i2') }}>Message<Smile className="size-5" /></span>
        <span className="grid size-10 place-items-center rounded-full" style={{ background: t('--a'), color: t('--oa') }}><Mic className="size-5" /></span>
      </div>
    </div>
  )
}
