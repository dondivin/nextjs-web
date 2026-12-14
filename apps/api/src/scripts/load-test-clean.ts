/*
 * Removes what `load-test.mjs --write` added: its messages (clientId "load-test-…"), its accounts
 * (load-test-…@oddsclub.test) and their group memberships and receipts. Nothing else.
 *   pnpm load-test:clean                 shows what would be removed
 *   pnpm load-test:clean --yes <name>    removes it; <name> = the database's name
 */
const run = async () => {
  process.env.OC_FOOTBALL_SYNC = 'false'
  process.env.OC_AUTO_SEED = 'false'   // only clean
  const { getPayload } = await import('payload')
  const { default: config } = await import('../payload.config')
  const payload = await getPayload({ config })
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const db = payload.db as any
  const name: string = db.connection.name
  const tag = { clientId: { $regex: '^load-test-[0-9a-f]{6}-\\d+-\\d+$' } }
  const found = await payload.find({ collection: 'members', where: { email: { like: '@oddsclub.test' } }, pagination: false, depth: 0, overrideAccess: true })
  const members = found.docs.filter((m) => /^load-test-[0-9a-f]{6}-\d+@oddsclub\.test$/.test(String(m.email)))
  const n = await db.collections['chat-messages'].countDocuments(tag)
  console.log(`Database "${name}": ${n} load-test messages, ${members.length} load-test accounts.`)
  const i = process.argv.indexOf('--yes')
  if (i < 0 || process.argv[i + 1] !== name) { console.log(`Nothing removed. To remove them: pnpm load-test:clean --yes ${name}`); return }
  await db.collections['chat-messages'].deleteMany(tag)
  for (const m of members) {
    await payload.delete({ collection: 'chat-room-members', where: { member: { equals: m.id } }, overrideAccess: true })
    await payload.delete({ collection: 'chat-receipts', where: { reader: { equals: String(m.id) } }, overrideAccess: true })
    await payload.delete({ collection: 'members', id: m.id, overrideAccess: true })
  }
  console.log('Removed.')
}
run().then(() => process.exit(0), (e) => { console.error(e); process.exit(1) })
