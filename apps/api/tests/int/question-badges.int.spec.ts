// @vitest-environment node
// What members answered to a group's questions shows as badges (owner, 2027-01-02): who sees which, and that a phone that
// was away learns of a new answer. TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('answers as badges', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), syncs: typeof import('@/chat/sync')
  let ana: string, ben: string, cleo: string, dan: string, id: string, q: string[]
  const as = (uid: string) => ({ payload, t: (k: string) => k, viewer: { kind: 'member', uid }, member: { id: uid, status: 'active' }, staff: null, perms: { createGroups: true, createChannels: true, maxRooms: 50 } }) as any
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: name.toLowerCase() + '@example.test', password: 'only-for-this-test-9' } })).id)
  const seen = async (uid: string) => (await chat.groups(as(uid), {})).groups.find((g: any) => g.id === id)?.badges
  const settled = () => new Promise((r) => setTimeout(r, 2100))
  const catchUp = async (uid: string, from: number) => {
    let cursor = from, groups: any
    for (let more = true; more;) { const r: any = await syncs.sync(as(uid), { cursor }); groups = r.groups ?? groups; cursor = r.cursor; more = r.more }
    return { cursor, badges: groups?.find((g: any) => g.id === id)?.badges, told: !!groups }
  }
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service'); syncs = await import('@/chat/sync')
    ;[ana, ben, cleo, dan] = [await person('Ana'), await person('Ben'), await person('Cleo'), await person('Dan')]
    id = (await chat.roomCreate(as(ana), { name: 'Hillside', kind: 'group', join: 'open', visibility: 'members', questions: [
      { text: 'Which block?', kind: 'choice', options: ['A', 'B'], required: true, badge: 'everyone' },
      { text: 'Which flat?', kind: 'text', required: false, badge: 'admins' },
      { text: 'Who invited you?', kind: 'text', required: false, badge: 'none' },
    ] })).id
    q = (await chat.groups(as(ana), {})).groups.find((g: any) => g.id === id)!.questions.map((x: any) => x.id)
  }, 60_000)
  afterAll(async () => { await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('everyone sees one kind, only admins the other, nobody the third; who is not in the group sees none', async () => {
    await chat.groupJoin(as(ben), { id, answers: { [q[0]]: 'A', [q[1]]: '12', [q[2]]: 'Kofi' } })
    await chat.groupJoin(as(cleo), { id, answers: { [q[0]]: 'B' } })
    expect(await seen(ana)).toEqual({ [ben]: ['A', '12'], [cleo]: ['B'] })
    expect(await seen(cleo)).toEqual({ [ben]: ['A'], [cleo]: ['B'] })
    expect(await seen(dan)).toBeUndefined()
  }, 30_000)

  it('a phone that was away learns of somebody else’s new answer', async () => {
    await settled()
    const before = await catchUp(cleo, 0)
    expect(before.badges[ben]).toEqual(['A'])
    expect((await catchUp(cleo, before.cursor)).told).toBe(false)
    await chat.groupAnswers(as(ben), { id, answers: { [q[0]]: 'B' } })
    await settled()
    expect((await catchUp(cleo, before.cursor)).badges?.[ben]).toEqual(['B'])
  }, 30_000)

  it('the setting changed: the badge goes and comes back', async () => {
    const set = async (badge: string) => {
      const g: any = (await chat.groups(as(ana), {})).groups.find((x: any) => x.id === id)
      await chat.roomUpdate(as(ana), { ...g, visibility: g.vis, questions: g.questions.map((x: any, i: number) => (i ? x : { ...x, badge })) })
    }
    await set('none')
    expect((await seen(cleo))?.[ben]).toBeUndefined()
    await set('everyone')
    expect((await seen(cleo))?.[ben]).toEqual(['B'])
  }, 30_000)
})
