// @vitest-environment node
// The store reviewers' sign-in: a fixed code for the addresses in the server's settings, and for nobody else.
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name> (left out: only the first part runs).
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
process.env.MAIL_TEST = 'on'
const GOOGLE = 'review-g@example.test', APPLE = 'review-a@example.test', CODE = '482915'
const set = (emails: string, code: string) => { process.env.REVIEW_EMAILS = emails; process.env.REVIEW_CODE = code }
beforeEach(() => set(`${GOOGLE}, ${APPLE.toUpperCase()}`, CODE))

describe('the settings', () => {
  it('only the addresses listed, whatever their case; off when one of the two is missing or poor', async () => {
    const { reviewCode, reviewNote, isReviewEmail } = await import('@/chat/review')
    expect([reviewCode(GOOGLE, null), reviewCode(' Review-A@example.test ', null), reviewCode('someone@example.test', null)]).toEqual([CODE, CODE, null])
    expect(reviewCode(GOOGLE, { memberRole: 'a-role' })).toBeNull()
    expect(reviewNote()).toContain('ON')
    expect(reviewNote()).not.toContain(CODE)
    for (const [emails, code] of [['', CODE], [GOOGLE, ''], [GOOGLE, '12345'], [GOOGLE, 'abcdef'], [GOOGLE, '111111'], [GOOGLE, '123456'], [GOOGLE, '654321'], [`${GOOGLE},oops`, CODE], [`${GOOGLE},b@c.de,c@c.de,d@c.de,e@c.de`, CODE]]) {
      set(emails, code)
      expect([reviewCode(GOOGLE, null), isReviewEmail(GOOGLE)], `${emails} ${code}`).toEqual([null, false])
      expect(reviewNote()).toContain('OFF')
    }
    set('', '')
    expect([reviewCode('', null), reviewNote()]).toEqual([null, null])
  })
})

describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('signing in', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, auth: typeof import('@/chat/auth'), mail: typeof import('@/chat/mail')
  const ctx = (m: any = null) => ({ payload, t: (k: string) => k, viewer: m ? { kind: 'member', uid: String(m.id) } : { kind: 'anon', uid: null }, member: m, staff: null, perms: {} }) as any
  const err = (p: Promise<unknown>) => p.then(() => 'ok', (e) => `${e.status} ${e.message}`)
  const start = (email: string, phone: string, more = {}) => auth.authStart(ctx(), { email, device: { id: phone, name: phone, platform: 'android' }, ...more }) as Promise<any>
  const enter = (c: any, code = CODE) => auth.authVerify(ctx(), { id: c.id, token: c.token, code }) as Promise<any>
  const account = async (email: string) => (await payload.find({ collection: 'members', where: { email: { equals: email } }, limit: 1, depth: 0, overrideAccess: true, showHiddenFields: true })).docs[0]
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    auth = await import('@/chat/auth'); mail = await import('@/chat/mail')
  }, 60_000)
  afterAll(async () => { await payload?.db?.destroy?.() })

  it('the first time it makes an ordinary account; after that the same code signs in, on any phone, with no email', async () => {
    const c = await start(GOOGLE, 'phone-one-1')
    expect(c.via).toBe('email')
    expect(await enter(c)).toEqual({ next: 'name' })
    const made = await auth.authName(ctx(), { id: c.id, token: c.token, name: 'Store Review' })
    expect([made.next, made.isNew, !!made.token]).toEqual(['done', true, true])
    expect((await account(GOOGLE)).memberRole ?? null).toBeNull()
    // another reviewer, while the first phone is still signed in: the code does not go to that phone
    for (const phone of ['phone-two-2', 'phone-three-3']) {
      const x = await start(GOOGLE, phone)
      expect(x.via).toBe('email')
      expect((await enter(x)).next).toBe('done')
    }
    expect(mail.testMails(GOOGLE)).toEqual([])
  }, 60_000)

  it('many sign-ins in one hour are fine; wrong codes still run out', async () => {
    for (let i = 0; i < 7; i++) expect((await enter(await start(GOOGLE, 'phone-many-' + i))).next).toBe('done')
    for (let i = 0; i < 6; i++) {
      const c = await start(APPLE, 'phone-guess-1')
      if (i) continue
      for (const left of [4, 3, 2, 1]) expect(await err(enter(c, '00000' + left))).toBe('400 auth.err.code')
      expect(await err(enter(c, '000009'))).toBe('410 auth.err.expired')
      expect(await err(enter(c)), 'the right code comes too late').toBe('410 auth.err.expired')
    }
    expect(await err(start(APPLE, 'phone-guess-1'))).toBe('429 auth.err.tooMany')
  }, 60_000)

  it('a two-step password a reviewer set does not lock the next one out', async () => {
    await auth.twoStepSet(ctx(await account(GOOGLE)), { password: 'left-by-a-reviewer' })
    expect((await account(GOOGLE)).twoStepHash).toBeTruthy()
    expect((await enter(await start(GOOGLE, 'phone-next-1'))).next).toBe('done')
    expect((await account(GOOGLE)).twoStepHash ?? null).toBeNull()
  }, 60_000)

  it('nobody else: the code opens no other account, nor one with a role, nor anything once it is off', async () => {
    const email = `someone-${Date.now()}@example.test`
    const someone = await payload.create({ collection: 'members', data: { displayName: 'Someone', email, password: 'x-test-password-1', status: 'active' }, overrideAccess: true })
    expect(await err(enter(await start(email, 'phone-thief-1')))).toBe('400 auth.err.code')
    expect(mail.testMails(email).length, 'they get their own code').toBe(1)

    // the address is listed, but the account was given a role
    const role = await payload.create({ collection: 'member-roles', data: { name: 'Helper ' + Date.now() }, overrideAccess: true })
    await payload.update({ collection: 'members', id: someone.id, data: { memberRole: role.id }, overrideAccess: true })
    set(email, CODE)
    expect(await err(enter(await start(email, 'phone-thief-1')))).toBe('400 auth.err.code')

    // switched off: an address that was listed gets its code by email, like everyone
    const once = `once-${Date.now()}@example.test`
    set(once, CODE)
    expect(await enter(await start(once, 'phone-late-1'))).toEqual({ next: 'name' })
    set('', '')
    expect(await err(enter(await start(once, 'phone-late-1')))).toBe('400 auth.err.code')
    expect(mail.testMails(once).length).toBe(1)
  }, 60_000)

  it('sending the code again keeps the same code', async () => {
    const c = await start(GOOGLE, 'phone-again-1')
    await payload.update({ collection: 'auth-challenges', id: c.id, data: { sentAt: new Date(Date.now() - 120e3).toISOString() }, overrideAccess: true })
    expect(((await auth.authResend(ctx(), { id: c.id, token: c.token })) as any).via).toBe('email')
    expect((await enter(c)).next).toBe('done')
  }, 60_000)
})
