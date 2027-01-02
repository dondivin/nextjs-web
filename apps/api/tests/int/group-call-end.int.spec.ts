// @vitest-environment node
// Who started a group call ends it for everybody; anyone else only leaves it (owner, 2027-01-02).
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('the end of a group call', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, calls: typeof import('@/chat/group-calls'), chat: typeof import('@/chat/service'), hub: typeof import('@/chat/hub')
  let ana: string, ben: string, cleo: string, dan: string, id: string, room: string, got: any[] = []
  const as = (uid: string) => ({ payload, t: (k: string) => k, viewer: { kind: 'member', uid }, member: { id: uid, status: 'active' }, staff: null, perms: { createGroups: true, createChannels: true, maxRooms: 50 } }) as any
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: name.toLowerCase() + '@example.test', password: 'only-for-this-test-9' } })).id)
  const doc = (call: string) => payload.findByID({ collection: 'group-calls', id: call, depth: 0, overrideAccess: true })
  const inIt = async (call: string) => ((await doc(call)).live as { uid: string }[]).map((p) => p.uid)
  const line = async () => (await chat.history(as(ana), { room, before: Date.now() + 60_000 })).list.filter((m) => m.note?.k === 'call').at(-1)?.note
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    calls = await import('@/chat/group-calls'); chat = await import('@/chat/service'); hub = await import('@/chat/hub')
    ;[ana, ben, cleo, dan] = [await person('Ana'), await person('Ben'), await person('Cleo'), await person('Dan')]
    id = (await chat.roomCreate(as(ana), { name: 'Bakery', kind: 'group', join: 'request', visibility: 'members' })).id
    room = 'g:' + id
    for (const uid of [ben, cleo, dan]) { await chat.roomMember(as(ana), { id, uid, action: 'invite' }); await chat.groupJoin(as(uid), { id }) }
    for (const uid of [cleo, dan]) hub.addClient({ id: 'c-' + uid, viewer: { kind: 'member', uid }, presence: { room: null, typing: false }, send: (e: any) => { if (e.type === 'gcall') got.push([uid, e.call.status, e.call.people.length]) } } as any)
  }, 60_000)
  beforeEach(() => { got = [] })
  afterAll(async () => { for (const uid of [cleo, dan]) hub?.removeClient('c-' + uid); await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })
  /** Ben starts it, Ana and Cleo come in; Dan's phone rings */
  const on = async () => {
    const b = await calls.gcallStart(as(ben), { room, kind: 'voice' }), call = b.call.id
    const a = await calls.gcallJoin(as(ana), { id: call }), c = await calls.gcallJoin(as(cleo), { id: call })
    got = []
    return { call, b: b.sid, a: a.sid, c: c.sid }
  }

  it('the starter hangs up: over for everybody, who is in it and whose phone rings; the chat line too', async () => {
    const x = await on()
    await calls.gcallLeave(as(ben), { id: x.call, sid: x.b })
    expect(await doc(x.call)).toMatchObject({ status: 'ended', live: [] })
    expect(got).toEqual(expect.arrayContaining([[cleo, 'ended', 0], [dan, 'ended', 0]]))
    expect(got).toHaveLength(2)
    expect(await line()).toMatchObject({ k: 'call', n: 3, id: x.call })
    expect((await line())?.live).toBeUndefined()
    await expect(calls.gcallJoin(as(dan), { id: x.call })).rejects.toThrow('calls.err.gone')
    expect(await calls.gcallBeat(as(ana), { id: x.call, sid: x.a })).toEqual({ gone: true })
    // another one can start at once, by someone else
    const next = await calls.gcallStart(as(ana), { room, kind: 'voice' })
    expect(next.call.by).toBe(ana)
    await calls.gcallLeave(as(ana), { id: next.call.id, sid: next.sid })
  }, 30_000)

  it('someone who joined hangs up: only they go; the last one out still ends it', async () => {
    const x = await on()
    await calls.gcallLeave(as(ana), { id: x.call, sid: x.a })
    expect((await doc(x.call)).status).toBe('live')
    expect(await inIt(x.call)).toEqual([ben, cleo])
    // (the starter's phone drops out, without hanging up: the others go on)
    await calls.gcallLeave(as(ben), { id: x.call, sid: x.b, stay: true })
    expect((await doc(x.call)).status).toBe('live')
    expect(await inIt(x.call)).toEqual([cleo])
    await calls.gcallLeave(as(cleo), { id: x.call, sid: x.c })
    expect((await doc(x.call)).status).toBe('ended')
  }, 30_000)

  it('the starter was taken out as silent and then hangs up: over; from an old visit while in it again: not', async () => {
    const x = await on()
    const again = await calls.gcallJoin(as(ben), { id: x.call })
    await calls.gcallLeave(as(ben), { id: x.call, sid: x.b })
    expect((await inIt(x.call)).sort()).toEqual([ana, ben, cleo].sort())
    await calls.leaveAll(payload, ben)   // (as the sweep does)
    expect((await inIt(x.call)).sort()).toEqual([ana, cleo].sort())
    await calls.gcallLeave(as(ben), { id: x.call, sid: again.sid })
    expect((await doc(x.call)).status).toBe('ended')
  }, 30_000)

  it('the group is gone: its call too', async () => {
    const x = await on()
    await calls.endRoomCall(payload, id)
    expect(await doc(x.call)).toMatchObject({ status: 'ended', live: [] })
  }, 30_000)
})
