// @vitest-environment node
// What a phone gets when someone calls it: the name, the photo and the colours of who calls (owner, 2026-12-31: "no
// profile image and name of who is calling when the phone was in sleep").
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name>.
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
process.env.PUSH_TEST = 'on'
process.env.NEXT_PUBLIC_SERVER_URL = 'https://api.example.test'
delete process.env.API_PUBLIC_URL

describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('a call push', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, push: typeof import('@/chat/push'), native: typeof import('@/chat/push-native')
  let photo: string, plain: string, me: string, avatar: any
  const tint = 'linear-gradient(135deg, #2F6FE0, #7A5AF8)'
  const member = async (displayName: string, more = {}) =>
    String((await payload.create({ collection: 'members', overrideAccess: true, data: { displayName, email: `${displayName.toLowerCase()}@example.test`, password: 'only-for-this-test-9', avatarGradient: tint, ...more } })).id)
  const rung = async (from: string, name: string) => {
    await push.pushToMember(payload, me, { call: true, title: name, body: 'Incoming voice call', i18n: { key: 'calls.push.voice', vars: {} }, tag: 'call:1', data: { kind: 'call', id: '1', from, name, video: '0' } })
    const n = native.testNotes('phone-1')[0]
    return native.fcmMessage('t', n) as any
  }

  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    push = await import('@/chat/push')
    native = await import('@/chat/push-native')
    const { storeAvatar } = await import('@/chat/avatar')
    const sharp = (await import('sharp')).default
    const png = await sharp({ create: { width: 600, height: 600, channels: 3, background: '#c33' } }).png().toBuffer()
    avatar = await storeAvatar(payload, new File([new Uint8Array(png)], 'a.png', { type: 'image/png' }), 'test')
    photo = await member('Ben', { avatar })
    plain = await member('Cleo')
    me = await member('Ana')
    await payload.create({ collection: 'push-subscriptions', overrideAccess: true, data: { kind: 'member', uid: me, endpoint: 'test:phone-1', channel: 'test', token: 'phone-1', locale: 'en' } })
  }, 60_000)
  // (the file too)
  afterAll(async () => { if (avatar) await payload.delete({ collection: 'media', id: avatar, overrideAccess: true }); await payload?.db?.connection?.dropDatabase?.(); await payload?.destroy?.() })

  it('with a photo: its whole address, the name and the colours', async () => {
    const m = await rung(photo, 'Ben')
    expect(m.data).toMatchObject({ kind: 'call', caller: photo, name: 'Ben', title: 'Ben', tint, body: 'Incoming voice call' })
    expect(m.data.pic).toMatch(/^https:\/\/api\.example\.test\/api\/media\/file\/avatar-test-\d+\.webp$/)
  })

  it('without one: the name and the colours for the initials', async () => {
    const m = await rung(plain, 'Cleo')
    expect(m.data).toMatchObject({ name: 'Cleo', tint })
    expect(m.data.pic).toBeUndefined()
  })
})
