/*
 * TalkBie on more than one device. An account has one main phone (number 1) and up to LINKED_MAX devices linked to it
 * (numbers 2 and up, never given twice). Signing in: src/chat/auth.ts (`auth-devices`).
 *
 * Linking, once the new device is signed in:
 *   1. it makes its own encryption keys and publishes them (`keys-upload`); the main phone gets `deviceLink` and a notification;
 *   2. both show the same 30 digits, made from both identity keys (each phone works them out itself). A server that swapped
 *      a key would show different digits;
 *   3. the main phone signs the new device's identity with its own (`device-approve`). Phones only write to a linked device
 *      whose signature they checked against the main phone's identity: the server can't add a device of its own.
 * Until then the device can't send or receive sealed messages.
 *
 * `device-remove` (from the main phone), signing out there, or the main phone signing out ends a device: its session, its
 * notifications, its keys. Contacts get `devicesChanged`, so nothing more is sealed for it and groups get new sender keys.
 */
import type { Payload } from 'payload'
import type { MemberDevice } from '../payload-types'
import { broadcast, dropSid, toUid } from './hub'
import { logChange } from './sync'
import { relationsOf } from './pm'
import { pushSignal, pushToMember } from './push'
import { ChatError, type Ctx } from './service'

type Body = Record<string, unknown>
const relId = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? String((x as { id: unknown }).id) : x ? String(x) : '')

/** devices next to the main phone */
export const LINKED_MAX = 2

/** 1 = the main phone (also the rows from before there were linked devices) */
export const numberOf = (d: { n?: number | null }) => d.n || 1

async function active(payload: Payload, uid: string) {
  const res = await payload.find({ collection: 'member-devices', where: { and: [{ member: { equals: uid } }, { active: { equals: true } }] }, sort: '-signedInAt', pagination: false, depth: 0, overrideAccess: true, showHiddenFields: true })
  return res.docs as MemberDevice[]
}

/** The device of this sign-in. (A sign-in without a session id: the main phone.) */
export async function deviceOfSid(payload: Payload, uid: string, sid?: string): Promise<MemberDevice | null> {
  const all = await active(payload, uid)
  return (sid ? all.find((d) => d.sid === sid) : all.find((d) => numberOf(d) === 1)) || null
}
export const linkedDevices = async (payload: Payload, uid: string) => (await active(payload, uid)).filter((d) => numberOf(d) > 1)

/** A number this account never used: old sessions of others with a device that is gone never fit the new one. */
export async function nextNumber(payload: Payload, uid: string) {
  const m = await payload.db.collections.members.findOneAndUpdate({ _id: uid }, { $inc: { deviceCount: 1 } }, { new: true, lean: true, projection: { deviceCount: 1 }, timestamps: false }) as { deviceCount?: number } | null
  return 1 + (m?.deviceCount || 1)
}

/** My contacts and my own devices: which devices I have changed. */
export async function devicesChanged(payload: Payload, uid: string) {
  const rels = await relationsOf(payload, uid)
  broadcast({ type: 'devicesChanged', uid }, { uids: [uid, ...rels.filter((r) => r.status === 'accepted').map((r) => r.uid)] })
  await logChange(payload, 'k:' + uid, 'devices', uid)
}

/** This device is out: told, disconnected, its session, notifications and keys gone. The account's others stay. */
export async function endDevice(payload: Payload, d: MemberDevice, reason: 'signout' | 'removed' | 'main' | 'replaced', tell = true) {
  const uid = relId(d.member), n = numberOf(d)
  await payload.update({ collection: 'member-devices', id: d.id, overrideAccess: true, data: { active: false, link: null, signedOutAt: new Date().toISOString(), endReason: reason } })
  if (d.sid) {
    await payload.db.collections.members.updateOne({ _id: uid }, { $pull: { sessions: { id: d.sid } } }, { timestamps: false })
    if (reason !== 'signout') broadcast({ type: 'signedOut', reason, device: { name: d.name || 'Device', platform: d.platform || null } }, { sids: [d.sid] })
    dropSid(d.sid)
  }
  await payload.delete({ collection: 'push-subscriptions', where: { and: [{ kind: { equals: 'member' } }, { uid: { equals: uid } }, { device: { equals: d.deviceId } }] }, overrideAccess: true })
  if (n > 1) {
    await payload.delete({ collection: 'e2ee-identities', where: { and: [{ member: { equals: uid } }, { n: { equals: n } }] }, overrideAccess: true })
    await payload.delete({ collection: 'e2ee-prekeys', where: { and: [{ member: { equals: uid } }, { deviceId: { equals: d.deviceId } }] }, overrideAccess: true })
    await payload.delete({ collection: 'e2ee-inbox', where: { and: [{ to: { equals: uid } }, { toN: { equals: n } }] }, overrideAccess: true })
    if (tell) await devicesChanged(payload, uid)
  }
}

/** Every linked device goes (the main phone signed out, or its keys are new: it has to approve them again). */
export async function endLinked(payload: Payload, uid: string, reason: 'main' | 'replaced') {
  const list = await linkedDevices(payload, uid)
  for (const d of list) await endDevice(payload, d, reason, false)
  if (list.length) await devicesChanged(payload, uid)
}

/** The device waiting for the main phone's approval, if one is (its app may have been closed when `deviceLink` came). */
export async function toApprove(payload: Payload, uid: string) {
  const d = (await linkedDevices(payload, uid)).find((x) => x.link === 'waiting')
  return d ? d.deviceId : null
}

/** A linked device published its keys: the main phone is asked to approve it. */
export async function askMain(ctx: Ctx, uid: string, d: MemberDevice) {
  const main = await deviceOfSid(ctx.payload, uid)
  if (!main?.sid) return
  const device = { name: d.name || 'Device', platform: d.platform || null }
  broadcast({ type: 'deviceLink', id: d.deviceId, device }, { sids: [main.sid] })
  void pushToMember(ctx.payload, uid, { title: ctx.t('devices.push.title'), body: ctx.t('devices.push.body', { device: device.name }), tag: 'deviceLink', data: { kind: 'deviceLink', id: d.deviceId }, i18n: { key: 'devices.push.body', vars: { device: device.name } } }, main.deviceId)
}

/** I answered call `id` on this device: my others stop ringing (those with the app closed by a silent push, which this one
 *  doesn't get: it would end its own call). */
export async function takenHere(ctx: Ctx, uid: string, id: string) {
  if (!(await linkedDevices(ctx.payload, uid)).length) return
  broadcast({ type: 'callTaken', id }, { uids: [uid] })
  const here = await deviceOfSid(ctx.payload, uid, ctx.sid)
  pushSignal(ctx.payload, [uid], { kind: 'callTaken', id }, 500, here?.deviceId)
}

async function fromMain(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const uid = String(ctx.member.id), me = await deviceOfSid(ctx.payload, uid, ctx.sid)
  if (!me || numberOf(me) !== 1) throw new ChatError(ctx.t('devices.err.main'), 403)
  const id = typeof b.id === 'string' ? b.id.slice(0, 64) : ''
  const d = (await linkedDevices(ctx.payload, uid)).find((x) => x.deviceId === id)
  if (!d) throw new ChatError(ctx.t('devices.err.gone'), 404)
  return { uid, d }
}

/** The main phone compared the digits: its signature of that device's identity (`identityKey`: the one it signed). */
export async function deviceApprove(ctx: Ctx, b: Body) {
  const { uid, d } = await fromMain(ctx, b)
  const sig = typeof b.sig === 'string' ? b.sig : '', n = numberOf(d)
  if (!/^[A-Za-z0-9+/]{86}==$/.test(sig)) throw new ChatError(ctx.t('e2ee.err.keys'))
  const keys = await ctx.payload.find({ collection: 'e2ee-identities', where: { and: [{ member: { equals: uid } }, { n: { equals: n } }] }, limit: 1, depth: 0, overrideAccess: true })
  if (!keys.docs[0] || keys.docs[0].identityKey !== b.identityKey) throw new ChatError(ctx.t('devices.err.gone'), 409)
  await ctx.payload.update({ collection: 'e2ee-identities', id: keys.docs[0].id, overrideAccess: true, data: { linkSig: sig } })
  await ctx.payload.update({ collection: 'member-devices', id: d.id, overrideAccess: true, data: { link: 'ok' } })
  await devicesChanged(ctx.payload, uid)
  return {}
}

/** Sign a linked device out, from the main phone. */
export async function deviceRemove(ctx: Ctx, b: Body) {
  const { d } = await fromMain(ctx, b)
  await endDevice(ctx.payload, d, 'removed')
  return {}
}
