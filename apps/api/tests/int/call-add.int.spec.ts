// @vitest-environment node
// Adding someone to a one-to-one call makes it a call of several people without a group (owner, 2027-01-02).
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('adding people to a call', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, one: typeof import('@/chat/calls'), many: typeof import('@/chat/group-calls'), hub: typeof import('@/chat/hub')
  let ana: string, ben: string, cleo: string, dan: string, eve: string, got: any[] = []
  const as = (uid: string) => ({ payload, t: (k: string, v?: any) => (v?.name ? `${k} ${v.name}` : k), viewer: { kind: 'member', uid }, member: { id: uid, status: 'active', displayName: 'N' + uid.slice(-2) }, staff: null, perms: {} }) as any
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: name.toLowerCase() + '@example.test', password: 'only-for-this-test-9' } })).id)
  const friends = (a: string, b: string) => payload.create({ collection: 'chat-requests', overrideAccess: true, data: { from: a, to: b, status: 'accepted', pairKey: [a, b].sort().join('_') } })
  const doc = (call: string) => payload.findByID({ collection: 'group-calls', id: call, depth: 0, overrideAccess: true })
  const raw = () => (payload.db as any).collections['group-calls']
  const to = (uid: string, type: string) => got.filter(([u, e]) => u === uid && e.type === type).map(([, e]) => e)
  const sdp = 'v=0\r\n'
  /** Ana calls Ben, who picks up */
  const talk = async (apps = { ana: true, ben: true }, kind = 'voice') => {
    const { id } = await one.callStart(as(ana), { to: ben, kind, sdp, adds: apps.ana })
    await one.callAnswer(as(ben), { id, sdp, adds: apps.ben })
    got = []
    return id
  }
  const over = async () => { for (const u of [ana, ben, cleo, dan, eve]) await many.leaveAll(payload, u); await raw().deleteMany({}); await payload.delete({ collection: 'calls', where: {}, overrideAccess: true }) }
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    one = await import('@/chat/calls'); many = await import('@/chat/group-calls'); hub = await import('@/chat/hub')
    ;[ana, ben, cleo, dan, eve] = [await person('Ana'), await person('Ben'), await person('Cleo'), await person('Dan'), await person('Eve')]
    for (const [a, b] of [[ana, ben], [ana, cleo], [ben, dan], [cleo, eve]]) await friends(a, b)
    for (const uid of [ana, ben, cleo, dan, eve]) hub.addClient({ id: 'c-' + uid, viewer: { kind: 'member', uid }, presence: { room: null, typing: false }, send: (e: any) => got.push([uid, e]) } as any)
  }, 60_000)
  beforeEach(async () => { await over(); got = [] }, 20_000)
  afterAll(async () => { for (const uid of [ana, ben, cleo, dan, eve]) hub?.removeClient('c-' + uid); await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('Ben adds Dan to the call Ana started: both go on, Dan rings, the clock goes on, Ana still ends it for all', async () => {
    const id = await talk(), started = (await payload.findByID({ collection: 'calls', id, overrideAccess: true })).answeredAt
    const b = await one.callAdd(as(ben), { id, uids: [dan] }), call = b.call.id
    expect(b.call).toMatchObject({ by: ana, kind: 'voice', invited: [ben, ana, dan], ringing: [{ uid: dan, by: ben }], since: Date.parse(started) })
    expect(b.call.room).toMatch(/^g:call-/)
    expect(b.busy).toEqual([])
    expect(b.call.people.map((p) => p.uid)).toEqual([ben, ana])
    expect(Object.keys(b.profiles).sort()).toEqual([ana, ben, dan].sort())
    // Ana's phone is sent over, and nobody hears that a call ended
    expect(to(ana, 'callMoved')).toEqual([{ type: 'callMoved', id, to: call }])
    expect(got.filter(([, e]) => e.type === 'callEnd')).toEqual([])
    expect(to(dan, 'gcall').map((e) => e.ring)).toEqual([true])
    expect(to(cleo, 'gcall')).toEqual([])
    expect((await one.callGet(as(ana), { id })).moved).toBe(call)
    // Ana's phone comes over: the same seat, a visit of its own
    const a = await many.gcallJoin(as(ana), { id: call })
    expect(a.call.people.map((p) => p.uid)).toEqual([ben, ana])
    expect(a.sid).not.toBe(b.call.people[1].sid)
    // Dan comes in and no longer rings; Dan adds nobody of Ana's
    const d = await many.gcallJoin(as(dan), { id: call })
    expect(d.call).toMatchObject({ ringing: [], invited: [ben, ana, dan] })
    await expect(many.gcallAdd(as(dan), { id: call, sid: d.sid, uids: [cleo] })).rejects.toThrow('calls.err.notContact')
    // Ana adds Cleo; Ben leaves and only Ben is out; Ana hangs up and it is over for all
    expect((await many.gcallAdd(as(ana), { id: call, sid: a.sid, uids: [cleo, ben] })).call.ringing).toEqual([{ uid: cleo, by: ana }])
    await many.gcallLeave(as(ben), { id: call, sid: b.sid })
    expect((await doc(call)).status).toBe('live')
    await many.gcallLeave(as(ana), { id: call, sid: a.sid })
    expect((await doc(call)).status).toBe('ended')
    expect(to(dan, 'gcall').at(-1).call.status).toBe('ended')
    expect(to(cleo, 'gcall').at(-1).call.status).toBe('ended')
    // one line each in the history: the call as a whole
    const mine = await one.calls(as(ana), {}), dans = await one.calls(as(dan), {}), cleos = await one.calls(as(cleo), {})
    expect(mine.calls).toEqual([])
    expect(mine.groups).toMatchObject([{ id: call, invited: [ben, ana, dan, cleo], missed: false }])
    expect(Object.keys(mine.profiles)).toEqual(expect.arrayContaining([ben, dan, cleo]))
    expect(dans.groups).toMatchObject([{ missed: false }])
    expect(cleos.groups).toMatchObject([{ missed: true }])
  }, 30_000)

  it('only who was asked in may see it or come in; it shows again after a reconnect', async () => {
    const r = await one.callAdd(as(ana), { id: await talk(), uids: [cleo] }), id = r.call.id
    for (const f of [many.gcallGet, many.gcallJoin]) await expect(f(as(dan), { id })).rejects.toThrow('calls.err.gone')
    await expect(many.gcallAdd(as(dan), { id, sid: r.sid, uids: [ben] })).rejects.toThrow('calls.err.gone')
    expect((await many.liveGroupCalls(payload, cleo)).map((c) => c.id)).toEqual([id])
    expect(await many.liveGroupCalls(payload, dan)).toEqual([])
    await expect(many.gcallStart(as(ana), { room: r.call.room, kind: 'voice' })).rejects.toThrow('chat.err.notAllowed')
  }, 30_000)

  it('not with an old app at the other end, a stranger, or someone who is in a call; the call goes on as it was', async () => {
    const old = await talk({ ana: true, ben: false })
    await expect(one.callAdd(as(ana), { id: old, uids: [cleo] })).rejects.toThrow('gcall.err.oldApp Ben')
    await one.callEnd(as(ana), { id: old })
    const id = await talk()
    await expect(one.callAdd(as(ana), { id, uids: [dan] })).rejects.toThrow('calls.err.notContact')
    await expect(one.callAdd(as(ana), { id, uids: [] })).rejects.toThrow('chat.err.notAllowed')
    await expect(one.callAdd(as(cleo), { id, uids: [ana] })).rejects.toThrow('calls.err.gone')
    const other = await one.callStart(as(cleo), { to: eve, kind: 'voice', sdp })
    await expect(one.callAdd(as(ana), { id, uids: [cleo] })).rejects.toThrow('gcall.err.busy Cleo')
    await one.callEnd(as(cleo), { id: other.id })
    expect((await payload.findByID({ collection: 'calls', id, overrideAccess: true })).status).toBe('accepted')
    expect(await raw().countDocuments({})).toBe(0)
  }, 30_000)

  it('both add someone at the same moment: one call, with both of them rung', async () => {
    const id = await talk()
    const all = await Promise.allSettled([one.callAdd(as(ana), { id, uids: [cleo] }), one.callAdd(as(ben), { id, uids: [dan] })])
    const lost = all.findIndex((r) => r.status === 'rejected')
    // (the one that came second by a hair asks again, as the app does)
    if (lost >= 0) await one.callAdd(as(lost ? ben : ana), { id, uids: [lost ? dan : cleo] })
    const live = await raw().find({ status: 'live' }).lean()
    expect(live).toHaveLength(1)
    expect(live[0].rings.map((r: any) => r.uid).sort()).toEqual([cleo, dan].sort())
    expect(live[0].live.map((p: any) => p.uid).sort()).toEqual([ana, ben].sort())
  }, 30_000)

  it('Cleo declines: the two see it and talk on; then one leaves and it is over for the other', async () => {
    const a = await one.callAdd(as(ana), { id: await talk(), uids: [cleo] }), id = a.call.id
    const b = await many.gcallJoin(as(ben), { id })
    await many.gcallDecline(as(cleo), { id })
    expect(to(ana, 'gcall').at(-1).call).toMatchObject({ status: 'live', ringing: [] })
    await many.gcallLeave(as(ben), { id, sid: b.sid })
    expect((await doc(id)).status).toBe('ended')
  }, 30_000)

  it('no answer: the ring ends after 45 s and is a missed call; alone with a phone still ringing the call waits for it', async () => {
    const a = await one.callAdd(as(ana), { id: await talk(), uids: [cleo] }), id = a.call.id
    const b = await many.gcallJoin(as(ben), { id })
    await many.gcallLeave(as(ben), { id, sid: b.sid })
    expect((await doc(id)).status).toBe('live')
    await raw().updateOne({ _id: id }, { $set: { 'rings.0.at': Date.now() - 46_000 } })
    expect((await many.gcallGet(as(ana), { id })).call.ringing).toEqual([])
    await many.groupCallsSweep(payload)
    expect((await doc(id)).status).toBe('ended')
    expect((await one.calls(as(cleo), {})).groups).toMatchObject([{ id, missed: true }])
  }, 30_000)

  it('eight people at most, those who ring counted', async () => {
    const a = await one.callAdd(as(ana), { id: await talk(), uids: [cleo] })
    const many7: string[] = []
    for (let i = 0; i < 6; i++) { const u = await person('P' + i); many7.push(u) }
    await expect(many.gcallAdd(as(ana), { id: a.call.id, sid: a.sid, uids: many7 })).rejects.toThrow('gcall.err.full')
  }, 30_000)

  it('an account that goes is out of it everywhere', async () => {
    const a = await one.callAdd(as(ana), { id: await talk(), uids: [cleo] })
    await many.forgetInCalls(payload, cleo)
    expect(await doc(a.call.id)).toMatchObject({ people: [ana, ben], rings: [], rung: [] })
  }, 30_000)
})
