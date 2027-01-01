import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import { iconVersion } from '@oddsclub/shared/brand'
import { isGradient } from '@oddsclub/shared/gradient'
import { roomKey } from '@oddsclub/shared/room-key'
import type { RoomCard } from '@oddsclub/shared/site-types'
import { getInvite, getSite } from '@/web/api'
import { siteMetadata } from '@/lib/site-metadata'
import { APP_NAME, appText, StoreBadges, storeLinks } from '@/site/store-badges'
import { PlainTop } from '@/legal/plain-top'
import '@/legal/legal.css'
import './invite.css'

/*
 * /<locale>/chat/join-<token>: a group's invite link, opened where the app isn't (with the app, the phone opens the app itself).
 * It says which group it is, as the app's own invite page does (apps/mobile/lib/ui/views/join_link), then how to join.
 * No betting on it: the app is for everyone.
 */
type Strings = Record<string, string>

/** "Group · 24 members" */
const sizeLine = (s: Strings, g: RoomCard) =>
  (s[roomKey(s, g.kind, g.members === 1 ? 'groups.sub1' : 'groups.sub')] || '').replace('{kind}', s['groups.kind.' + g.kind] || '').replace('{n}', String(g.members))

/** "Ana Ruiz" → "AR", "ana" → "AN": the same as in the app (OcFormat.initials) */
function initials(name: string) {
  const w = name.trim().split(/\s+/).filter(Boolean).map((x) => [...x])
  return (w.length === 0 ? '?' : w.length === 1 ? w[0].slice(0, 2).join('') : w[0][0] + w[w.length - 1][0]).toUpperCase()
}

export async function inviteMetadata(locale: string, token: string): Promise<Metadata> {
  const [data, group] = await Promise.all([getSite(locale), getInvite(token)])
  if (!data) return {}
  const s = data.cfg.strings
  return siteMetadata(data.brand, {
    title: group ? group.name : s['app.linkBroken'],
    description: group ? [sizeLine(s, group), group.description.replace(/\s+/g, ' ').trim().slice(0, 200)].filter(Boolean).join(' · ') : s['app.linkBrokenBody'],
    path: `/${locale}/chat/join-${token}`, siteName: APP_NAME, locale,
    // no picture: the app's icon (the site's own preview image is about the website)
    image: group?.image || { url: '/brand/icon/512?v=' + iconVersion(data.brand), width: 512, height: 512 },
    index: false,   // (the link is the key to the group)
  })
}

export async function InvitePage({ locale, token }: { locale: string; token: string }) {
  const [data, group] = await Promise.all([getSite(locale), getInvite(token)])
  if (!data) notFound()
  const s = data.cfg.strings, tf = (k: string) => appText(locale, k).replace('{siteName}', APP_NAME)
  return (
    <div className="legal invite">
      <PlainTop data={data} locale={locale} path={`chat/join-${token}`} />
      {group ? (
        <main>
          <div className="invite-pic" style={isGradient(group.gradient) ? { background: group.gradient, color: '#fff' } : undefined}>
            <span aria-hidden="true">{initials(group.name)}</span>
            {/* over the initials, which stay when it can't be loaded */}
            {group.image ? <div style={{ backgroundImage: `url("${group.image.url}")` }} /> : null}
          </div>
          <p className="invite-over">{s[roomKey(s, group.kind, 'app.joinByLink')]}</p>
          <h1>{group.name}</h1>
          <p className="invite-line">{sizeLine(s, group)}</p>
          {group.e2ee ? <p className="invite-line">{s['e2ee.encryptedGroup']}</p> : null}
          {group.description || group.rules ? (
            <section className="invite-words">
              {group.description ? <p>{group.description}</p> : null}
              {group.rules ? <><h2>{s[roomKey(s, group.kind, 'groups.rulesTitle')]}</h2><p>{group.rules}</p></> : null}
            </section>
          ) : null}
          <p className="invite-how">{tf('invite.how')}</p>
          <StoreBadges apps={storeLinks()} tf={tf} />
          <p className="invite-line">{s[group.kind === 'channel' ? 'app.invited.follow' : 'app.invited.group']}</p>
        </main>
      ) : (
        <main>
          <h1>{s['app.linkBroken']}</h1>
          <p className="invite-line">{s['app.linkBrokenBody']}</p>
        </main>
      )}
    </div>
  )
}
