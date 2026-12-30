import { describe, expect, it } from 'vitest'
import { fcmData, fcmMessage, type NativeNote } from '../../src/chat/push-native'

/* Google refuses a message whole when a data field has one of its own names: that is why no call ever rang on Android. */
const RESERVED = /^(from|message_type|notification|google.*|gcm.*)$/i
const words = { reply: 'Reply', hint: 'Write a reply', me: 'You', channel: 'Messages', failed: 'Not sent' }
const uid = '6b1e9be452f3730f6bbe9bf2'
const notes: Record<string, NativeNote> = {
  call: { title: 'Ben', body: 'Voice call', tag: 'call:1', call: true, data: { kind: 'call', id: '1', from: uid, name: 'Ben', video: '0', pic: 'https://api.example.com/a.jpg' } },
  missed: { title: 'Ben', body: 'Missed voice call', tag: 'call:1', data: { kind: 'missedCall', id: '1', from: uid, room: 'pm:' + uid } },
  silent: { title: '', body: '', tag: 'sync-callTaken', silent: true, data: { kind: 'callTaken', id: '1', from: uid } },
  message: { title: 'Ben', body: 'New message', tag: 'pm:' + uid, data: { kind: 'msg', room: 'pm:' + uid, id: '2', url: '/en/chat' }, msg: { who: 'Ben', said: 'New message', reply: true, draws: true, sealed: true, face: { pic: 'https://api.example.com/a.jpg', tint: 'linear-gradient(135deg, #2F6FE0, #7A5AF8)' }, words } },
}

describe('what Google gets', () => {
  for (const [name, n] of Object.entries(notes)) {
    it(`${name}: no reserved name, texts only`, () => {
      const { data } = fcmMessage('token', n) as { data: Record<string, unknown> }
      expect(Object.keys(data).filter((k) => RESERVED.test(k))).toEqual([])
      expect(Object.values(data).every((v) => typeof v === 'string')).toBe(true)
    })
  }

  it('a call still says who calls, at once and with high priority', () => {
    const m = fcmMessage('token', notes.call) as { data: Record<string, string>; android: { priority: string }; notification?: unknown }
    expect(m.data).toMatchObject({ kind: 'call', caller: uid, name: 'Ben', pic: 'https://api.example.com/a.jpg' })
    expect(m.android.priority).toBe('high')
    expect(m.notification).toBeUndefined()   // (data only: the app rings)
  })

  it('a sealed message says so, with the picture of who wrote it', () => {
    const { data } = fcmMessage('token', notes.message) as { data: Record<string, string> }
    expect(data).toMatchObject({ sealed: '1', pic: 'https://api.example.com/a.jpg', tint: 'linear-gradient(135deg, #2F6FE0, #7A5AF8)' })
  })

  it('any other reserved name is renamed, not sent', () => {
    expect(fcmData({ 'google.x': '1', gcm: '2', room: '3' })).toEqual({ 'x_google.x': '1', x_gcm: '2', room: '3' })
  })
})
