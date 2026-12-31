// @vitest-environment node
// What an invite link leads to, before joining (owner, 2026-12-31: "you are joining what???"): the group's name, picture, words and
// size; never who is in it; nothing joined by looking.
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }

describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('looking at an invite link', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), look: (ctx: any, body: any) => Promise<any>
  let ana: string, ben: string, room: string, photo: any
  const token = 'tok_en-12345', tint = 'linear-gradient(135deg, #2F6FE0, #7A5AF8)'
  const as = (uid: string | null) => ({ payload, t: (k: string) => k, viewer: uid ? { kind: 'member', uid } : { kind: 'anon', uid: null }, member: uid ? { status: 'active' } : null, staff: null, perms: {} }) as any
  const member = async (displayName: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName, email: `${displayName.toLowerCase()}@example.test`, password: 'only-for-this-test-9' } })).id)
  const inside = async () => (await payload.count({ collection: 'chat-room-members', overrideAccess: true })).totalDocs

  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service')
    look = (await import('@/chat/actions')).ACTIONS['join-look']
    const { storeAvatar } = await import('@/chat/avatar'), { setMembership } = await import('@/chat/groups'), sharp = (await import('sharp')).default
    const png = await sharp({ create: { width: 600, height: 600, channels: 3, background: '#3c3' } }).png().toBuffer()
    photo = await storeAvatar(payload, new File([new Uint8Array(png)], 'a.png', { type: 'image/png' }), 'look-test')
    ana = await member('Ana'); ben = await member('Ben')
    room = String((await payload.create({ collection: 'chat-rooms', overrideAccess: true, data: { name: 'Away Days', description: 'Coach trips', rules: 'Be on time', kind: 'group', join: 'invite', visibility: 'hidden', active: true, owner: ana, inviteToken: token, photo, gradient: tint } })).id)
    await setMembership(payload, room, ana, 'member')
  }, 60_000)
  // (the file too)
  afterAll(async () => { if (photo) await payload.delete({ collection: 'media', id: photo, overrideAccess: true }); await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('says what it is, even for a hidden group, and joins nothing', async () => {
    const before = await inside(), r = (await look(as(ben), { token })).room
    expect(r).toMatchObject({ id: room, name: 'Away Days', description: 'Coach trips', rules: 'Be on time', kind: 'group', gradient: tint, members: 1, e2ee: false, joined: false })
    expect(r.photo).toMatch(/avatar-look-test-\d+\.webp$/)
    expect(await inside()).toBe(before)
  })
  it('never says who is in it', async () => {
    const text = JSON.stringify(await look(as(ben), { token }))
    for (const x of [ana, 'Ana', 'example.test', token]) expect(text).not.toContain(x)
  })
  it('works before signing in, and knows who is in already', async () => {
    expect((await look(as(null), { token })).room).toMatchObject({ name: 'Away Days', joined: false })
    expect((await look(as(ana), { token })).room.joined).toBe(true)
    await chat.roomJoinLink(as(ben), { token })
    expect((await look(as(ben), { token })).room).toMatchObject({ joined: true, members: 2 })
  })
  it('the website says the same of it: for its invite page and link previews', async () => {
    const { roomCard } = await import('@/lib/site-data')
    const card = await roomCard('join-' + token)
    expect(card).toMatchObject({ name: 'Away Days', description: 'Coach trips', rules: 'Be on time', kind: 'group', members: 2, gradient: tint, e2ee: false })
    expect(card?.image?.url).toMatch(new RegExp(`^/brand/room/${room}\\?v=\\w+&t=${token}$`))
    for (const x of [ana, 'Ana', 'example.test']) expect(JSON.stringify(card)).not.toContain(x)
    // a hidden group by its address, a link that leads nowhere: nothing
    for (const x of ['g-' + room, 'join-another-token', 'join-', '']) expect(await roomCard(x)).toBeNull()
  })
  it('a link that leads nowhere: no room, not an error', async () => {
    for (const x of ['another-token', 'x', '', null, { $ne: 1 }]) expect(await look(as(ben), { token: x })).toEqual({ room: null })
    await expect(chat.roomJoinLink(as(ben), { token: 'another-token' })).rejects.toMatchObject({ status: 404 })
    await payload.update({ collection: 'chat-rooms', id: room, data: { active: false }, overrideAccess: true })
    expect(await look(as(ben), { token })).toEqual({ room: null })
    expect(await (await import('@/lib/site-data')).roomCard('join-' + token)).toBeNull()
  })
})
