/*
 * Test accounts for trying the API end to end (Swagger /docs, Postman, the mobile app). Development and staging only:
 * refuses to run when NODE_ENV=production.
 *
 *   pnpm seed:test            create them, or put them back as they were (safe to run again)
 *   pnpm seed:test --remove   remove them
 *
 * Password of every account: talkbie-test-1
 *   ana@talkbie.test    member, house rules accepted, role "Test: creator" (may create groups and channels, send pictures)
 *   ben@talkbie.test    member, already in a private chat with Ana
 *   cleo@talkbie.test   member, anyone may message her (pmPolicy everyone)
 *   team@talkbie.test   team account (role moderator: help chats, moderation). Only made when the main admin exists,
 *                        so it never becomes the back office's first owner.
 * Sample matches come from `pnpm seed`. Test notifications: PUSH_TEST=on (see /docs → Testing).
 */
process.env.OC_AUTO_SEED = 'false'

const PASSWORD = 'talkbie-test-1'
const MEMBERS = [
  { email: 'ana@talkbie.test', displayName: 'Ana Test', pmPolicy: 'request' as const, creator: true, avatarGradient: 'linear-gradient(135deg, #2F6FE0, #7CC242)' },
  { email: 'ben@talkbie.test', displayName: 'Ben Test', pmPolicy: 'request' as const, creator: false, avatarGradient: 'linear-gradient(135deg, #E0592F, #F2B33D)' },
  { email: 'cleo@talkbie.test', displayName: 'Cleo Test', pmPolicy: 'everyone' as const, creator: false, avatarGradient: 'linear-gradient(135deg, #8E44E0, #E04F9B)' },
]
const STAFF = { email: 'team@talkbie.test', name: 'Team Test' }
const ROLE = 'Test: creator'

async function main() {
  if (process.env.NODE_ENV === 'production') throw new Error('seed:test makes accounts with a known password: it does not run with NODE_ENV=production.')
  const { getPayload } = await import('payload')
  const { default: config } = await import('@payload-config')
  const { pairKey } = await import('../chat/pm')
  const { autoJoin } = await import('../chat/service')
  const payload = await getPayload({ config })
  const by = async (collection: 'members' | 'users', email: string) => (await payload.find({ collection, where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true })).docs[0]
  // (accounts made before 30 Dec 2026 have the old address: the same accounts, they get the new one)
  const find = async (collection: 'members' | 'users', email: string) => (await by(collection, email)) || (await by(collection, email.replace('@talkbie.', '@oddsclub.')))

  if (process.argv.includes('--remove')) {
    for (const m of MEMBERS) {
      const doc = await find('members', m.email)
      if (doc) { await payload.delete({ collection: 'members', id: doc.id, overrideAccess: true }); console.log('removed ' + m.email) }
    }
    const staff = await find('users', STAFF.email)
    if (staff) { await payload.delete({ collection: 'users', id: staff.id, overrideAccess: true }); console.log('removed ' + STAFF.email) }
    await payload.delete({ collection: 'member-roles', where: { name: { equals: ROLE } }, overrideAccess: true })
    return
  }

  // a role that may create rooms (the default role usually can't)
  const roles = await payload.find({ collection: 'member-roles', where: { name: { equals: ROLE } }, limit: 1, depth: 0, overrideAccess: true })
  const roleData = { name: ROLE, createGroups: true, createChannels: true, maxRooms: 5, sendPictures: true, privateChats: true, showBadge: false, isDefault: false }
  const role = roles.docs[0] ? await payload.update({ collection: 'member-roles', id: roles.docs[0].id, data: roleData, overrideAccess: true }) : await payload.create({ collection: 'member-roles', data: roleData, overrideAccess: true })

  // a fresh start: their "forgot password" requests go too (3 a day per email: test runs would hit the limit)
  await payload.delete({ collection: 'password-resets', where: { email: { in: [...MEMBERS.map((m) => m.email), STAFF.email] } }, overrideAccess: true })

  const ids: Record<string, string> = {}
  for (const m of MEMBERS) {
    const data = { displayName: m.displayName, email: m.email, password: PASSWORD, avatarGradient: m.avatarGradient, pmPolicy: m.pmPolicy, status: 'active' as const, mutedUntil: null, rulesAcceptedAt: new Date().toISOString(), memberRole: m.creator ? role.id : null }
    const doc = await find('members', m.email)
    const saved = doc ? await payload.update({ collection: 'members', id: doc.id, data, overrideAccess: true }) : await payload.create({ collection: 'members', data, overrideAccess: true })
    ids[m.email] = String(saved.id)
    if (!doc) await autoJoin(payload, String(saved.id))
    console.log(`${doc ? 'reset  ' : 'created'} ${m.email}`)
  }

  // Ana ↔ Ben: an open private chat
  const a = ids['ana@talkbie.test'], b = ids['ben@talkbie.test']
  const key = pairKey(a, b)
  const pair = await payload.find({ collection: 'chat-requests', where: { pairKey: { equals: key } }, limit: 1, depth: 0, overrideAccess: true })
  const req = { pairKey: key, from: a, to: b, status: 'accepted' as const, blockedBy: null, note: 'Test chat', respondedAt: new Date().toISOString() }
  if (pair.docs[0]) await payload.update({ collection: 'chat-requests', id: pair.docs[0].id, data: req, overrideAccess: true })
  else await payload.create({ collection: 'chat-requests', data: req, overrideAccess: true })
  console.log('private chat Ana ↔ Ben: open')

  const admins = await payload.count({ collection: 'users', overrideAccess: true })
  const staff = await find('users', STAFF.email)
  if (!staff && admins.totalDocs === 0) console.log(`skipped ${STAFF.email}: create the main admin first (the first back-office account becomes the owner)`)
  else {
    const data = { email: STAFF.email, name: STAFF.name, password: PASSWORD, roles: ['moderator' as const] }
    if (staff) await payload.update({ collection: 'users', id: staff.id, data, overrideAccess: true })
    else await payload.create({ collection: 'users', data, overrideAccess: true })
    console.log(`${staff ? 'reset  ' : 'created'} ${STAFF.email}`)
  }
  console.log(`\nPassword of every test account: ${PASSWORD}`)
}

main()
  .then(() => process.exit(0))
  .catch((e) => {
    console.error(e instanceof Error ? e.message : e)
    process.exit(1)
  })
