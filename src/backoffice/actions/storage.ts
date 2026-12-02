'use server'
import { randomBytes } from 'crypto'
import { revalidatePath } from 'next/cache'
import { actionUser, payloadClient, run } from '@/backoffice/lib/server'
import { storageLocationSchema, type StorageLocationForm } from '@/backoffice/lib/forms'
import { allLocations, forgetStorageSettings, fromStored, sealSecret, storageSettings, type Location, type StoredLocation } from '@/storage/locations'
import { driverFor, readAll } from '@/storage/drivers'
import { moveStatus, startMove, stopMove, storageUsage } from '@/storage/move'

/* Settings → Storage (owners only): where uploads are stored. Secret keys never come back to the browser. */

const done = () => { forgetStorageSettings(); revalidatePath('/admin/settings/storage') }
async function save(locations: StoredLocation[], active?: string | null) {
  const payload = await payloadClient()
  await payload.updateGlobal({ slug: 'storage-settings', data: { locations, ...(active !== undefined ? { active } : {}) } as never, overrideAccess: true })
  done()
}
const stored = async () => (await storageSettings(await payloadClient())).locations.map((l) => ({ ...l }))

/** Write, read back and delete a small test file. Also tries the public address, when one is set. */
async function check(loc: Location) {
  const d = driverFor(loc), key = `oddsclub-check/${randomBytes(6).toString('hex')}.txt`, body = Buffer.from('OddsClub storage check ' + new Date().toISOString())
  const step = async <T,>(what: string, fn: () => Promise<T>) => { try { return await fn() } catch (e) { throw new Error(`${what} failed: ${explain(e)}`) } }
  await step('Writing a test file', () => d.put(key, body, 'text/plain'))
  try {
    const back = await step('Reading it back', () => readAll(d, key))
    if (!back || !back.equals(body)) throw new Error('Reading it back failed: the file came back different.')
    let publicOk: boolean | null = null
    if (loc.publicUrl) {
      try { const r = await fetch(`${loc.publicUrl}/${key}`, { signal: AbortSignal.timeout(8000), cache: 'no-store' }); publicOk = r.ok } catch { publicOk = false }
    }
    return { publicOk }
  } finally {
    await d.remove(key).catch(() => {})
  }
}
function explain(e: unknown) {
  const x = e as { name?: string; message?: string; code?: string; $metadata?: { httpStatusCode?: number } }
  const s = x?.$metadata?.httpStatusCode
  if (x?.name === 'NoSuchBucket' || s === 404) return 'the bucket doesn’t exist at this address (check the bucket name, the address and the region).'
  if (x?.name === 'InvalidAccessKeyId' || x?.name === 'SignatureDoesNotMatch' || s === 401) return 'the keys were refused (check the key ID and the secret key).'
  if (x?.name === 'AccessDenied' || s === 403) return 'access denied (the key needs Read and Write on this bucket).'
  if (x?.code === 'ENOTFOUND' || x?.code === 'ECONNREFUSED' || x?.name === 'TimeoutError') return 'the address can’t be reached (check the endpoint).'
  if (x?.code === 'EACCES' || x?.code === 'EROFS') return 'the server may not write to that folder.'
  if (x?.code === 'ENOSPC') return 'the disk is full.'
  return x?.message || String(e)
}

export async function testStorageLocation(form: StorageLocationForm | { id: string }) {
  return run(async () => {
    await actionUser('owner')
    const payload = await payloadClient()
    let loc: Location | undefined
    if ('id' in form) loc = (await allLocations(payload)).find((l) => l.id === form.id)
    else {
      const d = storageLocationSchema.parse(form)
      const old = d.lid ? (await stored()).find((l) => l.lid === d.lid) : undefined
      loc = { ...fromStored({ ...d, lid: d.lid || 'test', secret: null }), secret: d.secret || (old ? fromStored(old).secret : null) }
    }
    if (!loc) throw new Error('That storage no longer exists.')
    if (loc.kind === 's3' && !loc.secret) throw new Error('Enter the secret key.')
    return check(loc)
  })
}

export async function saveStorageLocation(form: StorageLocationForm) {
  return run(async () => {
    await actionUser('owner')
    const d = storageLocationSchema.parse(form)
    const list = await stored()
    const i = d.lid ? list.findIndex((l) => l.lid === d.lid) : -1
    if (d.lid && i < 0) throw new Error('That storage no longer exists.')
    const lid = d.lid || 'b-' + randomBytes(4).toString('hex')
    if (!d.secret && i < 0) throw new Error('Enter the secret key.')
    const next: StoredLocation = {
      lid, name: d.name, provider: d.provider, endpoint: d.endpoint, region: d.region || 'auto', bucket: d.bucket, accessKeyId: d.accessKeyId,
      secret: d.secret ? sealSecret(lid, d.secret) : list[i].secret, publicUrl: d.publicUrl || null, pathStyle: d.pathStyle,
    }
    // never save something that doesn't work: files would be lost on upload
    await check({ ...fromStored(next), secret: d.secret || fromStored(list[i]).secret })
    if (i >= 0) list[i] = next; else list.push(next)
    await save(list)
    return { lid }
  })
}

export async function removeStorageLocation(lid: string) {
  return run(async () => {
    await actionUser('owner')
    const payload = await payloadClient()
    const st = await storageSettings(payload)
    if (st.active === lid) throw new Error('New uploads go there: choose another storage first.')
    const n = (await storageUsage(payload))[lid]?.files || 0
    if (n) throw new Error(`${n} file${n === 1 ? ' is' : 's are'} still stored there: move them first.`)
    await save(st.locations.filter((l) => l.lid !== lid).map((l) => ({ ...l })))
  })
}

export async function setActiveStorage(id: string) {
  return run(async () => {
    await actionUser('owner')
    const payload = await payloadClient()
    const loc = (await allLocations(payload)).find((l) => l.id === id)
    if (!loc) throw new Error('That storage no longer exists.')
    await check(loc)   // (a broken target would make every upload fail)
    await payload.updateGlobal({ slug: 'storage-settings', data: { active: id } as never, overrideAccess: true })
    done()
  })
}

export async function startStorageMove(deleteOld: boolean) {
  return run(async () => {
    await actionUser('owner')
    const payload = await payloadClient()
    const r = await startMove(payload, deleteOld)
    revalidatePath('/admin/settings/storage')
    return r
  })
}
export async function stopStorageMove() { return run(async () => { await actionUser('owner'); stopMove() }) }
export async function getStorageMove() { return run(async () => { await actionUser('owner'); return moveStatus() }) }
