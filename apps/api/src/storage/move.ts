/*
 * What is stored where (back office → Settings → Storage), and moving files from one location to another.
 * A move copies each file, checks the copy's size, records the new location on the file, then (if asked) deletes the old
 * copy. It runs in the background on the server (in one process when there are several) and can be resumed: files already
 * moved are skipped. Records are written straight to the database (no hooks: nothing is re-broadcast, "updated at" stays).
 */
import fs from 'fs/promises'
import type { Payload } from 'payload'
import { clusterOn, holdLock, onCluster, publish, sharedGet, sharedSet } from '../chat/cluster'
import { activeLocation, allLocations, keyFor, localRoot, locationById, unmarkedLocation, UPLOAD_COLLECTIONS, type Location } from './locations'
import { driverFor, readAll, samePlace } from './drivers'

/* eslint-disable @typescript-eslint/no-explicit-any */
const col = (payload: Payload, slug: string) => (payload.db as any).collections[slug]
const unmarked = { $or: [{ storageLocation: { $exists: false } }, { storageLocation: null }, { storageLocation: '' }] }

/** Files uploaded before locations existed get the location they are in now. */
export async function stampLocations(payload: Payload) {
  const where = unmarkedLocation()
  let n = 0
  for (const slug of UPLOAD_COLLECTIONS) n += (await col(payload, slug).updateMany(unmarked, { $set: { storageLocation: where } })).modifiedCount || 0
  if (n) payload.logger.info(`[storage] ${n} existing files recorded as stored in “${where}”`)
}

export type Usage = Record<string, { files: number; bytes: number }>
/** Files and bytes per location. */
export async function storageUsage(payload: Payload): Promise<Usage> {
  const out: Usage = {}
  for (const slug of UPLOAD_COLLECTIONS) {
    const rows = await col(payload, slug).aggregate([{ $group: { _id: '$storageLocation', files: { $sum: 1 }, bytes: { $sum: { $ifNull: ['$filesize', 0] } } } }])
    for (const r of rows) {
      const id = r._id || unmarkedLocation()
      out[id] = { files: (out[id]?.files || 0) + r.files, bytes: (out[id]?.bytes || 0) + r.bytes }
    }
  }
  return out
}

/** The disk that holds this server's uploads: total and free bytes. */
export async function serverDisk() {
  const dir = localRoot()
  await fs.mkdir(dir, { recursive: true }).catch(() => {})
  try { const s = await fs.statfs(dir); return { path: dir, total: s.blocks * s.bsize, free: s.bavail * s.bsize } } catch { return { path: dir, total: 0, free: 0 } }
}

export type MoveStatus = {
  running: boolean; to: string | null; toName: string | null; deleteOld: boolean
  total: number; done: number; skipped: number; failed: number; bytes: number
  startedAt: number | null; finishedAt: number | null; errors: string[]
}
const idle = (): MoveStatus => ({ running: false, to: null, toName: null, deleteOld: false, total: 0, done: 0, skipped: 0, failed: 0, bytes: 0, startedAt: null, finishedAt: null, errors: [] })
const g = globalThis as unknown as { __ocStorageMove?: MoveStatus & { stop?: boolean } }
const M: MoveStatus & { stop?: boolean } = g.__ocStorageMove || (g.__ocStorageMove = idle())

const share = () => (clusterOn() ? sharedSet('storage-move', JSON.stringify({ ...M, stop: undefined }), 7 * 86400e3) : Promise.resolve())
/** The move's progress (from whichever process runs it). */
export async function moveStatus(): Promise<MoveStatus> {
  if (M.running) return { ...M, stop: undefined } as MoveStatus
  const s = await sharedGet('storage-move')
  return s ? (JSON.parse(s) as MoveStatus) : ({ ...M, stop: undefined } as MoveStatus)
}
export function stopMove() { M.stop = true; publish('storage-move-stop', null) }   // (it may run in another process)
onCluster('storage-move-stop', () => { M.stop = true })

/** Start moving every file that isn't in the active location to it. Returns at once; follow it with moveStatus(). */
export async function startMove(payload: Payload, deleteOld: boolean): Promise<MoveStatus> {
  if (M.running || (await moveStatus()).running) throw new Error('A move is already running.')
  if (!(await holdLock('storage-move', 120_000))) throw new Error('A move is already running on another server process.')
  const to = await activeLocation(payload)
  driverFor(to)   // (fails early when it isn't usable)
  // (files in a location that isn't configured any more can't be read: left out)
  const usage = await storageUsage(payload), known = await allLocations(payload)
  const gone = Object.keys(usage).filter((id) => id !== 'legacy' && !known.some((l) => l.id === id))
  const where = { storageLocation: { $nin: [to.id, ...gone] } }
  let total = 0
  for (const slug of UPLOAD_COLLECTIONS) total += await col(payload, slug).countDocuments(where)
  Object.assign(M, idle(), { running: true, to: to.id, toName: to.name, deleteOld, total, startedAt: Date.now(), stop: false })
  await share()
  void runMove(payload, to, deleteOld, where).catch((e) => { M.errors.push(String((e as Error)?.message || e)); payload.logger.error({ err: e, msg: '[storage] move stopped' }) })
    .finally(async () => { M.running = false; M.finishedAt = Date.now(); await share() })
  return { ...M, stop: undefined } as MoveStatus
}

async function runMove(payload: Payload, to: Location, deleteOld: boolean, where: object) {
  const dst = driverFor(to)
  const froms = new Map<string, Location>()
  const fromOf = async (id: string) => { if (!froms.has(id)) froms.set(id, await locationById(payload, id)); return froms.get(id) as Location }
  let lastShare = 0
  for (const slug of UPLOAD_COLLECTIONS) {
    const cursor = col(payload, slug).find(where, { filename: 1, filesize: 1, mimeType: 1, storageLocation: 1, sizes: 1 }).lean().cursor()
    const batch: any[] = []
    const flush = async () => {
      await Promise.all(batch.splice(0).map((doc) => moveOne(payload, slug, doc, to, dst, deleteOld, fromOf)))
      if (Date.now() - lastShare > 1500) { lastShare = Date.now(); await share(); await holdLock('storage-move', 120_000) }
    }
    for await (const doc of cursor) {
      if (M.stop) { M.errors.push('Stopped by hand: start again to continue.'); return }
      batch.push(doc)
      if (batch.length >= 4) await flush()
    }
    await flush()
  }
}

async function moveOne(payload: Payload, slug: string, doc: any, to: Location, dst: ReturnType<typeof driverFor>, deleteOld: boolean, fromOf: (id: string) => Promise<Location>) {
  const from = await fromOf(doc.storageLocation || unmarkedLocation())
  const names = [doc.filename, ...Object.values(doc.sizes || {}).map((s: any) => s?.filename)].filter(Boolean) as string[]
  try {
    if (!samePlace(from, to)) {
      const src = driverFor(from)
      for (const name of names) {
        const a = keyFor(from, slug, name), b = keyFor(to, slug, name)
        const data = await readAll(src, a)
        if (!data) { M.skipped++; M.errors.push(`${slug}/${name}: not found in “${from.name}” (left as it is)`); return }
        await dst.put(b, data, doc.mimeType || 'application/octet-stream')
        const check = await dst.head(b)
        if (!check || check.size !== data.length) throw new Error('the copy is incomplete')
        M.bytes += data.length
      }
    }
    await col(payload, slug).updateOne({ _id: doc._id }, { $set: { storageLocation: to.id } })
    if (deleteOld && !samePlace(from, to)) {
      const src = driverFor(from)
      for (const name of names) await src.remove(keyFor(from, slug, name)).catch((e) => M.errors.push(`${slug}/${name}: copied, but the old copy could not be deleted (${(e as Error).message})`))
    }
    M.done++
  } catch (e) {
    M.failed++
    M.errors.push(`${slug}/${doc.filename}: ${(e as Error).message}`)
  }
  if (M.errors.length > 50) M.errors.splice(0, M.errors.length - 50)
}

/** Everything the Storage page shows. */
export async function storageOverview(payload: Payload) {
  const [locations, active, usage, disk, move] = await Promise.all([allLocations(payload), activeLocation(payload), storageUsage(payload), serverDisk(), moveStatus()])
  // locations files still point to but that are no longer configured (e.g. R2 removed from .env)
  for (const id of Object.keys(usage)) if (!locations.some((l) => l.id === id)) locations.push(await locationById(payload, id))
  return { locations, active: active.id, usage, disk, move }
}
