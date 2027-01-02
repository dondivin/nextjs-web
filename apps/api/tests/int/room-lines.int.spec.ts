// @vitest-environment node
// The lines a group writes about itself (owner, 2027-01-01): who joined and who invited them, who left, its new name…
// and who reads them, by every way a message reaches a phone. TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('a group’s lines', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), hub: typeof import('@/chat/hub'), syncs: typeof import('@/chat/sync')
  let ana: string, ben: string, cleo: string, dan: string, team: string
  const as = (uid: string, kind = 'member') => ({ payload, t: (k: string) => k, viewer: { kind, uid }, member: kind === 'member' ? { id: uid, status: 'active' } : null, staff: kind === 'staff' ? { id: uid } : null, perms: { createGroups: true, createChannels: true, maxRooms: 50 } }) as any
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: name.toLowerCase() + '@example.test', password: 'only-for-this-test-9' } })).id)
  const make = async (more: object = {}) => (await chat.roomCreate(as(ana), { name: 'Bakery', kind: 'group', join: 'request', visibility: 'members', ...more })).id
  const short = (m: any) => [m.sys?.k ?? 'msg', m.by, ...(m.sys?.uid ? [m.sys.uid] : []), ...(m.sys?.what ? [m.sys.what] : []), ...(m.sys?.off ? ['off'] : [])].join(' ')
  /** the same lines by every way: the list of groups, older messages, catching up */
  const reads = async (ctx: any, id: string) => {
    const a = ((await chat.groups(ctx, {})).gMsgs[id] || []).map(short)
    const b = (await chat.history(ctx, { room: 'g:' + id, before: Date.now() + 60_000 })).list.map(short)
    expect(b).toEqual(a)
    await new Promise((r) => setTimeout(r, 2100))   // (a change settles before it is synced)
    const c: string[] = []
    for (let cursor = 0, more = true; more;) { const r: any = await syncs.sync(ctx, { cursor }); c.push(...r.messages.filter((m: any) => m.room === 'g:' + id).map(short)); cursor = r.cursor; more = r.more }
    expect(c.sort()).toEqual([...a].sort())
    return a
  }
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service'); hub = await import('@/chat/hub'); syncs = await import('@/chat/sync')
    ;[ana, ben, cleo, dan] = [await person('Ana'), await person('Ben'), await person('Cleo'), await person('Dan')]
    team = String((await payload.create({ collection: 'users', overrideAccess: true, data: { name: 'Tess', email: 'tess@example.test', password: 'only-for-this-test-9', roles: ['admin'] } })).id)
  }, 60_000)
  afterAll(async () => { await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('says who came and how, who left and who was taken out', async () => {
    const id = await make({ contact: true })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'invite' })
    await chat.groupJoin(as(ben), { id })
    await chat.groupJoin(as(ben), { id })   // (again: nothing new)
    await chat.groupJoin(as(cleo), { id })
    await chat.roomMember(as(ana), { id, uid: cleo, action: 'accept' })
    await payload.update({ collection: 'chat-rooms', id, data: { inviteToken: 'token-123456' }, overrideAccess: true })
    await chat.roomJoinLink(as(dan), { token: 'token-123456' })
    await chat.roomJoinLink(as(dan), { token: 'token-123456' })
    await chat.groupLeave(as(dan), { id })
    await chat.groupLeave(as(dan), { id })
    await chat.roomMember(as(ana), { id, uid: cleo, action: 'remove' })
    const all = [`created ${ana}`, `invited ${ben} ${ana}`, `accepted ${ana} ${cleo}`, `link ${dan}`, `left ${dan}`, `removed ${ana} ${cleo}`]
    expect(await reads(as(ana), id)).toEqual(all)
    expect(await reads(as(ben), id)).toEqual(all)
    // (the names it needs come with them: who did it and who it is about)
    expect(Object.keys((await chat.history(as(ben), { room: 'g:' + id, before: Date.now() + 60_000 })).profiles).sort()).toEqual([ana, ben, cleo, dan].sort())
    const texts = (await chat.history(as(ana), { room: 'g:' + id, before: Date.now() + 60_000 })).list.map((m) => m.text)
    expect(texts).toEqual(['Ana created this group', 'Ben joined, invited by Ana', 'Ana accepted Cleo’s request to join', 'Dan joined with the invite link', 'Dan left', 'Ana removed Cleo'])
  }, 30_000)

  it('an invitation declined, a request refused: nobody hears of it', async () => {
    const id = await make({ contact: true })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'invite' })
    await chat.groupLeave(as(ben), { id })
    await chat.groupJoin(as(cleo), { id })
    await chat.roomMember(as(ana), { id, uid: cleo, action: 'decline' })
    expect(await reads(as(ana), id)).toEqual([`created ${ana}`])
  }, 30_000)

  it('where members can’t see each other, only admins and the person read it, live too', async () => {
    const id = await make({ contact: false })
    for (const uid of [ben, cleo]) { await chat.roomMember(as(ana), { id, uid, action: 'invite' }); await chat.groupJoin(as(uid), { id }) }
    const got: Record<string, string[]> = { ana: [], ben: [], team: [] }
    const listen = (name: string, kind: string, uid: string) => hub.addClient({ id: 'c-' + name, viewer: { kind, uid }, presence: { room: null, typing: false }, send: (e: any) => { if (e.type === 'msg') got[name].push(short(e.m)) } } as any)
    listen('ana', 'member', ana); listen('ben', 'member', ben); listen('team', 'staff', team)
    await chat.groupLeave(as(cleo), { id })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'admin' })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'admin' })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'unadmin' })
    for (const name of Object.keys(got)) hub.removeClient('c-' + name)
    expect(got.ana).toEqual([`left ${cleo}`])
    expect(got.ben).toEqual([`admin ${ana} ${ben}`, `admin ${ana} ${ben} off`])
    expect(got.team).toEqual([`left ${cleo}`, `admin ${ana} ${ben}`, `admin ${ana} ${ben} off`])
    expect(await reads(as(ana), id)).toEqual([`created ${ana}`, `invited ${ben} ${ana}`, `invited ${cleo} ${ana}`, `left ${cleo}`])
    expect(await reads(as(ben), id)).toEqual([`created ${ana}`, `invited ${ben} ${ana}`, `admin ${ana} ${ben}`, `admin ${ana} ${ben} off`])
  }, 30_000)

  it('someone reading before joining never learns who is in it', async () => {
    const id = await make({ contact: true, join: 'open', visibility: 'public', preview: true })
    await chat.groupJoin(as(ben), { id })
    const r = await chat.history(as(dan), { room: 'g:' + id, before: Date.now() + 60_000 })
    expect(r.list.map(short)).toEqual([`created ${ana}`])
    expect(Object.keys(r.profiles)).toEqual([ana])
  })

  it('its new name and description, once each; nothing when they stay', async () => {
    const id = await make()
    await chat.roomUpdate(as(ana), { id, name: 'Bakery', join: 'request', visibility: 'members' })
    await chat.roomUpdate(as(ana), { id, name: 'Bread', description: 'Warm', join: 'request', visibility: 'members' })
    expect(await reads(as(ana), id)).toEqual([`created ${ana}`, `name ${ana} Bread`, `about ${ana}`])
  }, 30_000)

  it('a channel never says who follows it', async () => {
    const { id } = await chat.roomCreate(as(ana), { name: 'News', kind: 'channel', join: 'open', visibility: 'public' })
    await chat.groupJoin(as(ben), { id })
    await chat.groupLeave(as(ben), { id })
    expect(await reads(as(ana), id)).toEqual([`created ${ana}`])
  }, 30_000)

  it('an encrypted group says since when I read it', async () => {
    const id = await make({ e2ee: true, visibility: 'hidden' })
    await chat.roomMember(as(ana), { id, uid: ben, action: 'invite' })
    await new Promise((r) => setTimeout(r, 30))
    const before = Date.now()
    await chat.groupJoin(as(ben), { id })
    const mine = (await chat.groups(as(ben), {})).groups.find((g) => g.id === id)
    expect(mine?.since).toBeGreaterThanOrEqual(before)
    const line = (await chat.history(as(ben), { room: 'g:' + id, before: Date.now() + 60_000 })).list.find((m) => m.sys?.k === 'invited')
    expect(line?.ts).toBeGreaterThanOrEqual(mine?.since as number)
    const plain = await make()
    expect((await chat.groups(as(ana), {})).groups.find((g) => g.id === plain)).not.toHaveProperty('since')
  })
})
