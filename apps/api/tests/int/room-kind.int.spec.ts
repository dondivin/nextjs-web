// @vitest-environment node
// Groups and channels are two things (owner, 2027-01-01): one never becomes the other, and each says things in its own words.
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { roomKey } from '@oddsclub/shared/room-key'
import { en, fr } from '@/i18n/strings'

describe('a channel’s own words', () => {
  it('every one of them is the twin of a group’s text, in both languages, with the same blanks', () => {
    const twins = Object.keys(en).filter((k) => /^(rooms|groups|gi|app)\..*\.channel$/.test(k) && !/\.(kind|invited)\.channel$|^groups\.gate\.channel$|^groups\.err\.channel$/.test(k))
    expect(twins.length).toBeGreaterThan(40)
    const blanks = (s: string) => [...s.matchAll(/\{\w+\}/g)].map((m) => m[0]).sort().join()
    for (const k of twins) {
      const base = k.slice(0, -'.channel'.length)
      expect(en[base], base).toBeTruthy()
      expect(blanks(en[k]), k).toBe(blanks(en[base]))
      expect(blanks(fr[k] || ''), k + ' fr').toBe(blanks(en[base]))
      if (k === 'rooms.owns.channel') continue // (how many "groups and channels" one can own)
      expect(en[k], k).not.toMatch(/\b(group|join|member)s?\b/i)
      expect(fr[k], k + ' fr').not.toMatch(/\b(groupe|rejoin\w*|membre)s?\b(?! et cha)/i)
    }
  })
  it('a group, and a text without a twin, say the usual', () => {
    expect(roomKey(en, 'group', 'groups.join')).toBe('groups.join')
    expect(roomKey(en, 'channel', 'groups.join')).toBe('groups.join.channel')
    expect(roomKey(en, 'channel', 'rooms.create')).toBe('rooms.create')
  })
})

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('a group stays a group, a channel a channel', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, chat: typeof import('@/chat/service'), ana: string
  const as = (uid: string, kind = 'member') => ({ payload, t: (k: string) => k, viewer: { kind, uid }, member: { id: uid, status: 'active' }, staff: null, perms: { createGroups: true, createChannels: true, maxRooms: 9 } }) as any
  const read = (id: string) => payload.findByID({ collection: 'chat-rooms', id, depth: 0, overrideAccess: true })
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    chat = await import('@/chat/service')
    ana = String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: 'Ana', email: 'ana@example.test', password: 'only-for-this-test-9' } })).id)
  }, 60_000)
  afterAll(async () => { await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('the app can’t turn one into the other, nor can the team', async () => {
    for (const [kind, other] of [['group', 'channel'], ['channel', 'group']] as const) {
      const { id } = await chat.roomCreate(as(ana), { name: 'Bakery', kind, join: 'request', visibility: 'members' })
      for (const who of [as(ana), as(ana, 'staff')]) await expect(chat.roomUpdate(who, { id, name: 'Bakery', kind: other })).rejects.toThrow('rooms.err.kindFixed')
      await expect(payload.update({ collection: 'chat-rooms', id, data: { kind: other }, overrideAccess: true })).rejects.toThrow()
      // the same kind, or none said (an older page): its settings are saved and it stays what it is
      await chat.roomUpdate(as(ana), { id, name: 'Bakery 2', kind, join: 'request', visibility: 'members' })
      await chat.roomUpdate(as(ana), { id, name: 'Bakery 3', join: 'request', visibility: 'members' })
      expect(await read(id)).toMatchObject({ name: 'Bakery 3', kind })
    }
  })
  it('a channel is refused in its own words', async () => {
    await expect(chat.roomCreate(as(ana), { name: 'x', kind: 'channel' })).rejects.toThrow('rooms.err.name.channel')
    const { id } = await chat.roomCreate(as(ana), { name: 'News', kind: 'channel', join: 'invite', visibility: 'public' })
    const ben = String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName: 'Ben', email: 'ben@example.test', password: 'only-for-this-test-9' } })).id)
    await expect(chat.groupJoin(as(ben), { id })).rejects.toThrow('groups.err.inviteOnly.channel')
  })
})
