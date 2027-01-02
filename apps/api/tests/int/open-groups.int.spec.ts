// @vitest-environment node
// A new group is open among its members; who writes and who sends links are its admins' choice; links to known dangerous
// sites are refused; a chat request notifies once, without its note (owner, 2027-01-02).
// TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { EventEmitter } from 'events'
import https from 'https'
import { PassThrough } from 'stream'
import { afterAll, afterEach, beforeAll, describe, expect, it, vi } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false'; process.env.PUSH_TEST = 'on' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('open groups, links, requests', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), pm: typeof import('@/chat/pm'), safety: typeof import('@/chat/link-safety'), calls: typeof import('@/chat/group-calls'), native: typeof import('@/chat/push-native'), preview: typeof import('@/chat/preview')
  let ana: string, ben: string, cleo: string, team: string
  const as = (uid: string, kind = 'member') => ({ payload, t: (k: string) => k, viewer: { kind, uid }, member: kind === 'member' ? { id: uid, status: 'active', displayName: 'x' } : null, staff: kind === 'staff' ? { id: uid } : null, perms: { createGroups: true, createChannels: true, maxRooms: 50, privateChats: true } }) as any
  let n = 0
  const person = async (name: string) => String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: name, email: `p${n++}@example.test`, password: 'only-for-this-test-9' } })).id)
  const make = async (more: object = {}) => (await chat.roomCreate(as(ana), { name: 'Bakery', kind: 'group', join: 'invite', visibility: 'hidden', ...more })).id
  const room = async (uid: string, id: string) => (await chat.groups(as(uid), {})).groups.find((g: any) => g.id === id) as any
  const say = (uid: string, where: object, text: string, kind?: string) => chat.send(as(uid, kind), { ...where, text })
  const change = (id: string, more: object) => chat.roomUpdate(as(ana), { id, name: 'Bakery', join: 'invite', visibility: 'hidden', ...more })
  const withBen = async (more: object = {}) => { const id = await make(more); await chat.roomMember(as(ana), { id, uid: ben, action: 'invite' }); await chat.groupJoin(as(ben), { id }); return id }
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service'); pm = await import('@/chat/pm'); safety = await import('@/chat/link-safety'); calls = await import('@/chat/group-calls'); native = await import('@/chat/push-native'); preview = await import('@/chat/preview')
    ;[ana, ben, cleo] = [await person('Ana'), await person('Ben'), await person('Cleo')]
    team = String((await payload.create({ collection: 'users', overrideAccess: true, data: { name: 'Tess', email: 'tess@example.test', password: 'only-for-this-test-9', roles: ['admin'] } })).id)
    await payload.create({ collection: 'chat-requests', overrideAccess: true, data: { from: ana, to: ben, status: 'accepted', pairKey: pm.pairKey(ana, ben) } })
  }, 60_000)
  afterAll(async () => { await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })
  afterEach(() => { safety.setUnsafeSites([]); vi.restoreAllMocks() })

  it('a new group: everyone writes, sees and can write to each other, admins send links; a channel stays as it was', async () => {
    expect(await room(ana, await make())).toMatchObject({ contact: true, post: 'everyone', links: 'admins' })
    expect(await room(ana, await make({ contact: false }))).toMatchObject({ contact: false })   // (chosen otherwise when it is made)
    expect(await room(ana, await make({ kind: 'channel', name: 'News', post: 'everyone', links: 'everyone' }))).toMatchObject({ contact: false, post: 'admins', links: 'admins' })
  }, 30_000)

  it('a group from before keeps what it has, also when an older app saves it', async () => {
    const id = String((await payload.create({ collection: 'chat-rooms', overrideAccess: true, data: { name: 'Old', kind: 'group', join: 'invite', owner: ana, active: true } })).id)
    expect(await room(ana, id)).toMatchObject({ contact: false, post: 'everyone', links: 'admins' })
    await change(id, { post: 'admins', links: 'everyone', contact: true })
    await change(id, {})
    expect(await room(ana, id)).toMatchObject({ contact: true, post: 'admins', links: 'everyone' })
  }, 30_000)

  it('links: admins only, until the group lets everyone; also when a message is changed', async () => {
    const id = await withBen(), g = { room: 'g:' + id }
    await say(ana, g, 'see bbc.com/news')
    await expect(say(ben, g, 'see bbc.com/news')).rejects.toThrow('rule.linksAdmins')
    const mine = await say(ben, g, 'see this')
    await expect(chat.edit(as(ben), { id: mine.id, text: 'see bbc.com' })).rejects.toThrow('rule.linksAdmins')
    await change(id, { links: 'everyone' })
    await say(ben, g, 'see bbc.com/news 12345678901')
      .then(() => expect.unreachable(), (e: Error) => expect(e.message).toBe('rule.phones'))   // (the other rules still hold)
    await say(ben, g, 'see bbc.com/news')
    await chat.edit(as(ben), { id: mine.id, text: 'see bbc.com' })
    await say(ben, { pmTo: ana }, 'see bbc.com/news')
    await expect(say(ben, { room: 'lounge' }, 'see bbc.com')).rejects.toThrow('rule.noLinks')
    const ch = await make({ kind: 'channel', name: 'News' })
    await say(ana, { room: 'g:' + ch }, 'see bbc.com/news')
  }, 30_000)

  it('only its admins write: the others are told so, and are still in its calls', async () => {
    const id = await withBen({ post: 'admins' }), g = { room: 'g:' + id }
    expect(await room(ben, id)).toMatchObject({ canPost: false, canRead: true, post: 'admins' })
    await expect(say(ben, g, 'hello')).rejects.toThrow('groups.err.adminsOnly')
    await say(ana, g, 'hello')
    await expect(calls.gcallStart(as(ben), { ...g, kind: 'voice' })).rejects.toThrow('groups.err.adminsOnly')
    const on = await calls.gcallStart(as(ana), { ...g, kind: 'voice' })
    expect((await calls.gcallStart(as(ben), { ...g, kind: 'voice' })).call.id).toBe(on.call.id)
    await change(id, { post: 'everyone' })
    await say(ben, g, 'hello')
  }, 30_000)

  it('a link to a known dangerous site goes nowhere, from nobody; the big shared hosts and near names pass', async () => {
    safety.setUnsafeSites(['www.bad-bank.test.com', 'evil.org', 'docs.google.com', 'page.weebly.com'])
    for (const l of ['bad-bank.test.com/login', 'https://www.bad-bank.test.com', 'http://login.evil.org/x?y', 'see EVIL.org.']) await expect(say(ana, { pmTo: ben }, l), l).rejects.toThrow('rule.unsafeLink')
    await expect(say(team, { dmTo: ben }, 'https://evil.org', 'staff')).rejects.toThrow('rule.unsafeLink')
    for (const l of ['https://docs.google.com/d/1', 'https://test.com', 'https://notevil.org', 'https://weebly.com', 'https://other.weebly.com']) await say(ana, { pmTo: ben }, l)
    await expect(say(ana, { pmTo: ben }, 'https://page.weebly.com')).rejects.toThrow('rule.unsafeLink')
    expect(await preview.linkPreview(as(ana), { url: 'https://evil.org/a' })).toEqual({ preview: null, unsafe: true })
  }, 30_000)

  it('a short address that leads there is found when its preview is asked', async () => {
    safety.setUnsafeSites(['evil.org'])
    const asked: string[] = []
    vi.spyOn(https, 'request').mockImplementation(((u: URL, _o: unknown, cb: (r: any) => void) => {
      asked.push(String(u))
      const req: any = new EventEmitter()
      req.end = () => { const res: any = new PassThrough(); res.statusCode = 302; res.headers = { location: 'https://evil.org/login' }; cb(res) }
      req.destroy = () => {}
      return req
    }) as never)
    expect(await preview.linkPreview(as(ana), { url: 'https://short.example.com/1' })).toEqual({ preview: null, unsafe: true })
    expect(asked).toEqual(['https://short.example.com/1'])   // (the dangerous site itself is never visited)
    expect(await preview.linkPreview(as(ana), { url: 'https://short.example.com/1' })).toEqual({ preview: null, unsafe: true })   // (kept)
    await expect(chat.send(as(ana), { pmTo: ben, text: 'https://short.example.com/1', preview: 'https://short.example.com/1' })).rejects.toThrow('rule.unsafeLink')
  }, 30_000)

  it('a chat request notifies once: the name, never the note; an Android that draws it gets the picture too', async () => {
    const box = (t: string) => native.testNotes(t), ask = (from: string, to: string) => chat.chatRequest({ ...as(from) }, { to, note: 'my secret plan' })
    await payload.create({ collection: 'push-subscriptions', overrideAccess: true, data: { kind: 'member', uid: cleo, channel: 'test', endpoint: 'test:test-new', token: 'test-new', notes: true, draws: true, locale: 'en' } })
    await payload.create({ collection: 'push-subscriptions', overrideAccess: true, data: { kind: 'member', uid: cleo, channel: 'test', endpoint: 'test:test-old', token: 'test-old', locale: 'en' } })
    await ask(ben, cleo)
    await vi.waitFor(() => expect(box('test-new').length + box('test-old').length).toBe(2), 5000)
    expect(box('test-old')[0]).toMatchObject({ title: 'Ben', tag: 'request:' + ben, data: { kind: 'request', room: 'requests', id: ben } })
    expect(box('test-old')[0].msg).toBeUndefined()
    expect(box('test-new')[0].msg).toMatchObject({ who: 'Ben', draws: true, reply: false, face: { tint: expect.any(String) } })
    expect(native.fcmMessage('t', box('test-new')[0])).toMatchObject({ data: { kind: 'request', room: 'requests', who: 'Ben', said: box('test-new')[0].body } })
    expect(native.fcmMessage('t', box('test-new')[0])).not.toHaveProperty('notification')
    expect(JSON.stringify([box('test-new'), box('test-old')])).not.toContain('secret')
    await ask(ben, cleo)   // (still waiting)
    await chat.chatRespond(as(ben), { uid: cleo, action: 'cancel' })
    await ask(ben, cleo)   // (taken back, asked again)
    // at most ten an hour, whoever they come from
    for (let i = 0; i < 12; i++) await ask(await person('P' + i), cleo)
    await new Promise((r) => setTimeout(r, 800))
    expect(box('test-old').length).toBe(10)
    expect(box('test-old').filter((x) => x.title === 'Ben').length).toBe(1)
  }, 60_000)
})
