// @vitest-environment node
// An invitation to a group or a channel is a message in the private chat with who invites (owner, 2027-01-02), and it
// notifies. TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'

const { toMember, forMessage } = vi.hoisted(() => ({ toMember: vi.fn(async () => {}), forMessage: vi.fn() }))
vi.mock('@/chat/push', async (real) => ({ ...(await real<object>()), pushToMember: toMember, pushForMessage: forMessage }))

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('invitations', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), pm: typeof import('@/chat/pm'), hub: typeof import('@/chat/hub')
  let ana: string, ben: string, cleo: string, dan: string, team: string
  const as = (uid: string, kind = 'member') => ({ payload, t: (k: string) => k, viewer: { kind, uid }, member: kind === 'member' ? { id: uid, status: 'active' } : null, staff: kind === 'staff' ? { id: uid } : null, perms: { createGroups: true, createChannels: true, maxRooms: 50 } }) as any
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: name.toLowerCase() + '@example.test', password: 'only-for-this-test-9' } })).id)
  const make = async (more: object = {}) => (await chat.roomCreate(as(ana), { name: 'Bakery', kind: 'group', join: 'invite', visibility: 'hidden', ...more })).id
  const invite = (id: string, uid: string, by = as(ana)) => chat.roomMember(by, { id, uid, action: 'invite' })
  const read = async (me: string, room: string) => (await chat.history(as(me), { room, before: Date.now() + 60_000 })).list
  const card = async (me: string, room: string) => (await read(me, room)).filter((m) => m.invite)
  const room = async (uid: string, id: string) => (await chat.groups(as(uid), {})).groups.find((g: any) => g.id === id)
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service'); pm = await import('@/chat/pm'); hub = await import('@/chat/hub')
    ;[ana, ben, cleo, dan] = [await person('Ana'), await person('Ben'), await person('Cleo'), await person('Dan')]
    team = String((await payload.create({ collection: 'users', overrideAccess: true, data: { name: 'Tess', email: 'tess@example.test', password: 'only-for-this-test-9', roles: ['admin'] } })).id)
    const pair = (from: string, to: string, status: string) => payload.create({ collection: 'chat-requests', overrideAccess: true, data: { from, to, status, pairKey: pm.pairKey(from, to) } })
    await pair(ana, ben, 'accepted'); await pair(ana, dan, 'blocked')
  }, 60_000)
  afterAll(async () => { await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })
  beforeEach(() => { toMember.mockClear(); forMessage.mockClear() })

  it('comes as a message with a card in the private chat, live and with a notification', async () => {
    const live: any[] = []
    hub.addClient({ id: 'c-ben', viewer: { kind: 'member', uid: ben }, presence: { room: null, typing: false }, send: (e: any) => { if (e.type === 'msg') live.push(e.m) } } as any)
    const id = await make()
    await invite(id, ben)
    hub.removeClient('c-ben')
    const [m, ...more] = await card(ben, 'pm:' + ana)
    expect(more).toEqual([])
    expect(m).toMatchObject({ by: ana, room: pm.pmRoom(ana, ben), invite: { id, name: 'Bakery', kind: 'group' } })
    expect(m.text).toContain('Bakery')
    expect(live.filter((x) => x.invite).map((x) => x.id)).toEqual([m.id])
    expect(forMessage.mock.calls.map((c: any) => [c[1].kind, c[1].room, c[1].text])).toEqual([['invite', pm.pmRoom(ana, ben), 'Bakery']])
    expect(toMember).not.toHaveBeenCalled()
    expect(await room(ben, id)).toMatchObject({ status: 'invited', invitedBy: ana })
    // taken back and sent again: the same message works, no second one
    await chat.roomMember(as(ana), { id, uid: ben, action: 'remove' })
    expect(await room(ben, id)).toBeUndefined()
    await invite(id, ben)
    await invite(id, ben)
    expect((await card(ben, 'pm:' + ana)).length).toBe(1)
    await chat.groupJoin(as(ben), { id })
    expect(await room(ben, id)).toMatchObject({ status: 'member' })
    expect((await room(ben, id))?.invitedBy).toBeUndefined()
  }, 30_000)

  it('the same for a channel', async () => {
    const id = await make({ kind: 'channel', name: 'Bread news' })
    await invite(id, ben)
    const m = (await card(ben, 'pm:' + ana)).find((x) => x.invite?.id === id)
    expect(m?.invite).toMatchObject({ kind: 'channel', name: 'Bread news' })
    expect((forMessage.mock.calls[0] as any)[1].kind).toBe('inviteChannel')
  }, 30_000)

  it('someone I don’t chat with gets a notification and no message; the room says who invites them', async () => {
    const id = await make()
    await invite(id, cleo)
    expect(forMessage).not.toHaveBeenCalled()
    expect(toMember.mock.calls.map((c: any) => [c[1], c[2].title, c[2].data])).toEqual([[cleo, 'Ana', { kind: 'invite', room: 'g:' + id }]])
    expect(await room(cleo, id)).toMatchObject({ status: 'invited', invitedBy: ana })
    expect((await payload.count({ collection: 'chat-messages', where: { card: { contains: id } }, overrideAccess: true })).totalDocs).toBe(0)
  }, 30_000)

  it('nobody is invited by someone they blocked', async () => {
    const id = await make()
    await expect(invite(id, dan)).rejects.toMatchObject({ status: 403 })
    expect(await room(dan, id)).toBeUndefined()
    expect(toMember).not.toHaveBeenCalled()
  }, 30_000)

  it('the team’s invitation comes in the help chat', async () => {
    const id = await make()
    await invite(id, cleo, as(team, 'staff'))
    expect((await card(cleo, 'support')).map((m) => m.invite?.id)).toEqual([id])
  }, 30_000)

  it('can’t be edited or forwarded', async () => {
    const id = await make()
    await invite(id, ben)
    const m = (await card(ben, 'pm:' + ana)).find((x) => x.invite?.id === id)!
    await expect(chat.edit(as(ana), { id: m.id, text: 'Other words' })).rejects.toBeTruthy()
    await expect(chat.forward(as(ben), { ids: [m.id], id: m.id, to: ['pm:' + cleo], rooms: [] })).rejects.toBeTruthy()
  }, 30_000)

  it('strangers are notified only so many times a minute', async () => {
    const id = await make()
    const people = await Promise.all(Array.from({ length: 24 }, (_, i) => person('Guest' + i)))
    for (const p of people) await invite(id, p)
    expect(toMember.mock.calls.length).toBeLessThanOrEqual(20)
    expect(await room(people[23], id)).toMatchObject({ status: 'invited' })
  }, 60_000)
})
