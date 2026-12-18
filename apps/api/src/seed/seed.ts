/*
 * Seed: loads the prototype's content into MongoDB.
 * Runs automatically when the server starts (payload.config.ts → onInit), and manually with `pnpm seed`.
 * Safe to run again: it only ADDS what is missing (it never overwrites text edited in the back office).
 * `pnpm seed --force-strings` overwrites every translation value with the built-in ones.
 */
import type { Payload } from 'payload'
import { en, fr, contextFor } from '../i18n/strings'
import { databaseIsEmpty, restoreSnapshot, snapshotExists } from './snapshot'
import { seedBiography } from './biography'
import { suggestUsername } from '../chat/username'

const PARTNERS = [
  { name: '1xBet', slug: '1xbet', order: 1, colors: { night: '#264165', navy: '#2F5480', navy2: '#3A69A1', panel: '#2F5480', blue: '#3A69A1', sky: '#D6DEE7', cta: '#88AB45', ink: '#FFFFFF', odds: '#264165', oddBg: '#E9EDF1', tint: '#D6DEE7', deep: '#1E3452', mute: '#B9CBE0', nav: '#2F5480' } },
  { name: '888STARZ', slug: '888starz', order: 2, colors: { night: '#262626', navy: '#2B2B2B', navy2: '#3D3D3D', panel: '#343434', blue: '#8C1B11', sky: '#EA3323', cta: '#CF2C1E', ink: '#FFFFFF', odds: '#262626', oddBg: '#EDEDED', tint: '#EFEFEF', deep: '#1C1C1C', mute: '#B5B5B5', nav: '#8C1B11' } },
  { name: 'Melbet', slug: 'melbet', order: 3, colors: { night: '#1A1A1A', navy: '#212121', navy2: '#2E2E2E', panel: '#2E2E2E', blue: '#3B3B3B', sky: '#F4BB41', cta: '#F4BB41', ink: '#212121', odds: '#212121', oddBg: '#F6F6F6', tint: '#DEDEDE', deep: '#121212', mute: '#B6B6B6', nav: '#212121' } },
  { name: 'Betwinner', slug: 'betwinner', order: 4, colors: { night: '#254D3A', navy: '#32644C', navy2: '#418161', panel: '#32644C', blue: '#418161', sky: '#B4E15D', cta: '#F7CF47', ink: '#212121', odds: '#254D3A', oddBg: '#EAF1EE', tint: '#D8E7E1', deep: '#1B3A2C', mute: '#B5D0C3', nav: '#32644C' } },
]

function today(h: number, m: number) {
  const d = new Date()
  d.setHours(h, m, 0, 0)
  return d.toISOString()
}

// the old house rules this app started with: if the database still holds exactly these, they are replaced by TERMS
const OLD_RULE_TITLES = ['Respect everyone', 'No links or contact details', 'No paid tips or "fixed matches"', 'No other promo codes or referral links', 'No spam', 'Keep it on topic']

// default Terms and agreements (the team edits them in the back office: Terms and agreements)
const TERMS = [
  { icon: 'shield', en: ['Using TalkBie', 'TalkBie is a chat app for friends, groups and live football scores. By creating an account you agree to these terms. If you do not agree, please do not use the app.'], fr: ['Utiliser TalkBie', 'TalkBie est une application de discussion pour les amis, les groupes et les scores de football en direct. En créant un compte, vous acceptez ces conditions. Si vous n’êtes pas d’accord, merci de ne pas utiliser l’application.'] },
  { icon: 'shield', en: ['Your account', 'Use an email address you can read, keep your sign-in codes private and do not share your account. You are responsible for what is done with your account.'], fr: ['Votre compte', 'Utilisez une adresse e-mail que vous pouvez lire, gardez vos codes de connexion privés et ne partagez pas votre compte. Vous êtes responsable de ce qui est fait avec votre compte.'] },
  { icon: 'heart', en: ['Be respectful', 'No insults, hate, threats or harassment, and nothing sexual, violent or illegal. Banter about teams is fine, abuse of people is not.'], fr: ['Soyez respectueux', 'Pas d’insultes, de haine, de menaces ni de harcèlement, et rien de sexuel, de violent ou d’illégal. Les taquineries entre supporters sont permises, pas les abus envers les personnes.'] },
  { icon: 'nolink', en: ['No spam or scams', 'Do not send spam, scams, fake offers or the same message again and again. Links and contact details may be blocked to protect everyone.'], fr: ['Pas de spam ni d’arnaques', 'N’envoyez pas de spam, d’arnaques, de fausses offres ni le même message en boucle. Les liens et coordonnées peuvent être bloqués pour protéger tout le monde.'] },
  { icon: 'shield', en: ['Your messages and privacy', 'You decide what you send, and it is delivered to the people you send it to. Chats marked with a lock are end-to-end encrypted: only the people in the chat can read them. We use your email to sign you in and keep your account safe, and your name and picture are shown to the people you chat with.'], fr: ['Vos messages et votre vie privée', 'Vous décidez de ce que vous envoyez, et cela est remis aux personnes à qui vous l’envoyez. Les discussions marquées d’un cadenas sont chiffrées de bout en bout : seules les personnes de la discussion peuvent les lire. Nous utilisons votre e-mail pour vous connecter et protéger votre compte, et votre nom et votre photo sont montrés aux personnes avec qui vous discutez.'] },
  { icon: 'ball', en: ['Football scores', 'Scores and match information are for your enjoyment and may be late or wrong. TalkBie is not a betting service and does not take bets.'], fr: ['Scores de football', 'Les scores et les informations de match sont là pour votre plaisir et peuvent arriver en retard ou être inexacts. TalkBie n’est pas un service de paris et ne prend aucun pari.'] },
  { icon: 'shield', en: ['Reports and removal', 'You can report messages and people. The team can remove messages and mute or remove accounts that break these terms.'], fr: ['Signalements et suppression', 'Vous pouvez signaler des messages et des personnes. L’équipe peut supprimer des messages et rendre muets ou supprimer les comptes qui enfreignent ces conditions.'] },
  { icon: 'clock', en: ['Changes', 'We may update these terms. If we do, the app will tell you, and using the app after that means you accept the new terms.'], fr: ['Modifications', 'Nous pouvons mettre à jour ces conditions. Si c’est le cas, l’application vous le dira, et continuer à l’utiliser signifie que vous acceptez les nouvelles conditions.'] },
]

const BANNED = ['fuck','fuk','shit','bitch','cunt','asshole','bastard','dickhead','wanker','motherf','nigg','fagg','retard','whore','slut','idiot','moron','stupid','kys','killyourself','pute','merde','connard','salope','encule']

export async function seed(payload: Payload, opts: { forceStrings?: boolean } = {}) {
  const forceStrings = !!opts.forceStrings
  const log = (m: string) => payload.logger.info('[seed] ' + m)

  // a fresh, empty database + a snapshot of a real one (pnpm data:export) → bring that data back first;
  // the rest of the seed then only adds texts that newer code needs
  if (snapshotExists()) {
    if (await databaseIsEmpty(payload)) await restoreSnapshot(payload, { log })
    else log(`the database "${(payload.db as unknown as { connection: { db: { databaseName: string } } }).connection.db.databaseName}" already has data, so the snapshot was not restored (nothing to do). To replace its data with the snapshot: pnpm seed --restore --yes`)
  }

  // languages
  for (const l of [
    { code: 'en', name: 'English', nativeName: 'English', dir: 'ltr' as const, order: 1, enabled: true, isDefault: true },
    { code: 'fr', name: 'French', nativeName: 'Français', dir: 'ltr' as const, order: 2, enabled: true, isDefault: false },
  ]) {
    const found = await payload.find({ collection: 'languages', where: { code: { equals: l.code } }, limit: 1 })
    if (!found.docs.length) { await payload.create({ collection: 'languages', data: l }); log('language ' + l.code) }
  }

  // translations (add missing keys / missing languages; never overwrite edits unless --force-strings)
  const existing = await payload.find({ collection: 'translations', pagination: false, depth: 0 })
  const byKey = new Map(existing.docs.map((d) => [d.key, d]))
  let created = 0, updated = 0
  for (const key of Object.keys(en)) {
    const want: Record<string, string> = { en: en[key] }
    if (fr[key]) want.fr = fr[key]
    const doc = byKey.get(key)
    if (!doc) {
      await payload.create({ collection: 'translations', data: { key, context: contextFor(key), values: Object.entries(want).map(([locale, value]) => ({ locale, value })) } })
      created++
      continue
    }
    const values = ((doc.values || []) as { locale: string; value?: string | null }[]).map((v) => ({ locale: v.locale, value: v.value || '' }))
    let changed = false
    for (const [locale, value] of Object.entries(want)) {
      const row = values.find((v) => v.locale === locale)
      if (!row) { values.push({ locale, value }); changed = true }
      else if (forceStrings && row.value !== value) { row.value = value; changed = true }
    }
    if (changed) { await payload.update({ collection: 'translations', id: doc.id, data: { values } }); updated++ }
  }
  log(`translations: ${created} created, ${updated} updated`)

  // partners
  const partnerIds: Record<string, string | number> = {}
  for (const p of PARTNERS) {
    const found = await payload.find({ collection: 'partners', where: { slug: { equals: p.slug } }, limit: 1 })
    if (found.docs.length) { partnerIds[p.slug] = found.docs[0].id; continue }
    const doc = await payload.create({ collection: 'partners', data: { ...p, active: true, texts: [] } })
    partnerIds[p.slug] = doc.id
    log('partner ' + p.name)
  }

  // matches: none are seeded (no sample data) — the team adds real matches in the back office (/admin/matches)

  // member roles: the default one (a setting, not sample data) — more roles are made in the back office (/admin/roles)
  const rc = await payload.count({ collection: 'member-roles', overrideAccess: true })
  if (!rc.totalDocs) {
    await payload.create({ collection: 'member-roles', overrideAccess: true, data: { name: 'Member', description: 'Everyone, by default', color: '#3E63DD', isDefault: true, order: 0, createGroups: false, createChannels: false, maxRooms: 0, sendPictures: false, privateChats: true, showBadge: false } })
    log('member role: Member (default)')
  }

  // site settings
  const site = await payload.findGlobal({ slug: 'site-settings' })
  if (!site.defaultPartner) {
    await payload.updateGlobal({ slug: 'site-settings', data: { siteName: site.siteName || 'TalkBie', defaultPartner: partnerIds['1xbet'] as string, agentName: site.agentName || 'TalkBie team' } })
    log('site settings')
  }

  // every member has an @username (people search for it): members from before get one made from their name
  const noHandle = await payload.find({ collection: 'members', where: { or: [{ username: { exists: false } }, { username: { equals: '' } }, { username: { equals: null } }] }, pagination: false, depth: 0, overrideAccess: true, select: { displayName: true } })
  for (const m of noHandle.docs) {
    const username = await suggestUsername(payload, String(m.displayName || ''), String(m.id))
    await payload.update({ collection: 'members', id: m.id, data: { username }, overrideAccess: true })
  }
  if (noHandle.docs.length) log(`usernames given to ${noHandle.docs.length} members`)

  // chat settings
  const chat = await payload.findGlobal({ slug: 'chat-settings' })
  const enTitle = (t: unknown) => (Array.isArray(t) ? (t.find((x: { locale?: string }) => x.locale === 'en') as { value?: string } | undefined)?.value : undefined) || ''
  const stillOld = !!chat.rules?.length && chat.rules.length === OLD_RULE_TITLES.length && chat.rules.every((r, i) => enTitle(r.title) === OLD_RULE_TITLES[i])
  if (!chat.rules || !chat.rules.length || stillOld) {
    await payload.updateGlobal({
      slug: 'chat-settings',
      data: {
        slowModeSeconds: chat.slowModeSeconds ?? 0,
        maxLength: chat.maxLength ?? 400,
        rules: TERMS.map((r) => ({
          icon: r.icon as 'age',
          title: [{ locale: 'en', value: r.en[0] }, { locale: 'fr', value: r.fr[0] }],
          body: [{ locale: 'en', value: r.en[1] }, { locale: 'fr', value: r.fr[1] }],
        })),
        bannedWords: (chat.bannedWords && chat.bannedWords.length ? chat.bannedWords : BANNED.map((word) => ({ word }))),
      },
    })
    log(stillOld ? 'chat settings (the old house rules became Terms and agreements)' : 'chat settings')
  }

  // the owner's biography page (/<locale>/about)
  await seedBiography(payload, log)

  log('done')
}
