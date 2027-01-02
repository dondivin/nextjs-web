import type { Payload } from 'payload'
import { en } from '../i18n/strings'
import { profilesFor } from './data'
import { onceIn } from './once'
import { pushToMember } from './push'
import { atMost } from './rate'

/*
 * Someone asks for a private chat: the other person gets a notification with their name and picture, never the note they
 * wrote. Once: a request that waits is not told again, nor one taken back and sent again the same day. At most ten an hour
 * per person, whoever they come from: the rest are found in the app, with their number on the Chats button.
 */
const firstTime = onceIn('request', 24 * 3600e3)
const room = atMost(10, 3600e3)

/** Never throws: the request itself went through. */
export async function tellRequested(payload: Payload, from: string, to: string) {
  try {
    if (!(await firstTime(`${from}>${to}`)) || !room(to)) return
    const name = (await profilesFor(payload, [from]))[from]?.name || ''
    await pushToMember(payload, to, { title: name.slice(0, 40), body: en['request.push'], tag: 'request:' + from, data: { kind: 'request', room: 'requests', id: from }, face: from, i18n: { key: 'request.push', vars: {} } })
  } catch (e) {
    payload.logger.error({ err: e, msg: '[chat] chat request not told' })
  }
}
