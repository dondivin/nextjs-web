/*
 * Where uploaded files live (back office → Settings → Storage; guide: docs/STORAGE.md).
 *
 *   local   this server's disk (STORAGE_DIR, default ./uploads), always available
 *   env     the Cloudflare R2 bucket from .env (R2_*), when those variables are set: where earlier uploads are
 *   legacy  files uploaded before locations existed, without R2: the project folder (Payload's own default)
 *   b-…     storage services added in the back office (Backblaze B2, R2, Wasabi, S3… anything S3-compatible)
 *
 * Every file records its location (`storageLocation`), so changing where NEW files go never breaks older ones; the move tool
 * copies them across. Secret keys are stored locked with CHAT_MASTER_KEY and never sent to the browser.
 */
import path from 'path'
import type { Payload } from 'payload'
import { onCluster, publish } from '../chat/cluster'
import { openWithMaster, sealWithMaster } from '../chat/crypto'

export type Provider = 'b2' | 'r2' | 'wasabi' | 'aws' | 'spaces' | 'other'
export type Location = {
  id: string
  name: string
  kind: 'local' | 's3'
  builtIn: boolean
  provider?: Provider
  root?: string          // local: folder
  endpoint?: string; region?: string; bucket?: string; accessKeyId?: string; secret?: string | null; pathStyle?: boolean
  publicUrl?: string     // public address of the files (CDN / bucket domain): pictures of the site load from there
  flat?: boolean         // keys without the collection folder (the R2 bucket of .env, as before)
  missing?: boolean      // referenced by files but not configured any more
}
export type StoredLocation = {
  lid: string; name: string; provider: Provider; endpoint: string; region?: string | null; bucket: string
  accessKeyId: string; secret?: string | null; publicUrl?: string | null; pathStyle?: boolean | null
}
type Settings = { active: string | null; locations: StoredLocation[] }

export const UPLOAD_COLLECTIONS = ['media', 'chat-images', 'chat-voice', 'member-stickers', 'chat-files', 'story-media', 'story-files', 'chat-attachments', 'backups'] as const
export type UploadCollection = (typeof UPLOAD_COLLECTIONS)[number]

export const localRoot = () => path.resolve(process.env.STORAGE_DIR || 'uploads')
const trimUrl = (s?: string | null) => (s || '').trim().replace(/\/+$/, '')

export const envLocation = (): Location | null =>
  process.env.R2_ACCOUNT_ID && process.env.R2_BUCKET && process.env.R2_ACCESS_KEY_ID && process.env.R2_SECRET_ACCESS_KEY
    ? {
        id: 'env', name: 'Cloudflare R2 (server settings)', kind: 's3', builtIn: true, provider: 'r2', flat: true,
        endpoint: `https://${process.env.R2_ACCOUNT_ID}.r2.cloudflarestorage.com`, region: 'auto', bucket: process.env.R2_BUCKET,
        accessKeyId: process.env.R2_ACCESS_KEY_ID, secret: process.env.R2_SECRET_ACCESS_KEY, publicUrl: trimUrl(process.env.R2_PUBLIC_URL) || undefined,
      }
    : null
const LOCAL: () => Location = () => ({ id: 'local', name: 'This server', kind: 'local', builtIn: true, root: localRoot() })
const LEGACY: () => Location = () => ({ id: 'legacy', name: 'This server (older uploads)', kind: 'local', builtIn: true, root: process.cwd() })
/** Where files without a recorded location are: the R2 bucket when configured, otherwise the project folder. */
export const unmarkedLocation = () => (envLocation() ? 'env' : 'legacy')

const secretAad = (lid: string) => 'storage:' + lid
export const sealSecret = (lid: string, secret: string) => sealWithMaster(secret, secretAad(lid))
const openSecret = (lid: string, stored?: string | null) => (stored ? openWithMaster(stored, secretAad(lid)) : null)

export function fromStored(s: StoredLocation): Location {
  return {
    id: s.lid, name: s.name, kind: 's3', builtIn: false, provider: s.provider, endpoint: trimUrl(s.endpoint), region: s.region || 'auto',
    bucket: s.bucket, accessKeyId: s.accessKeyId, secret: openSecret(s.lid, s.secret), publicUrl: trimUrl(s.publicUrl) || undefined, pathStyle: !!s.pathStyle,
  }
}

/* ---------- settings, cached (every upload and download asks) ---------- */
type Cache = { at: number; settings: Settings } | null
const g = globalThis as unknown as { __ocStorage?: { cache: Cache } }
const S = g.__ocStorage || (g.__ocStorage = { cache: null })
const forgetLocal = () => { S.cache = null }
/** After a change in the back office: this process and the others read the settings again. */
export function forgetStorageSettings() { forgetLocal(); publish('storage', null) }
onCluster('storage', forgetLocal)

export async function storageSettings(payload: Payload): Promise<Settings> {
  if (S.cache && Date.now() - S.cache.at < 30_000) return S.cache.settings
  const doc = (await payload.findGlobal({ slug: 'storage-settings', depth: 0, overrideAccess: true })) as unknown as { active?: string | null; locations?: StoredLocation[] | null }
  const settings: Settings = { active: doc.active || null, locations: doc.locations || [] }
  S.cache = { at: Date.now(), settings }
  return settings
}

/** Every known location (built-in + added). */
export async function allLocations(payload: Payload): Promise<Location[]> {
  const st = await storageSettings(payload)
  return [LOCAL(), ...(envLocation() ? [envLocation() as Location] : []), ...st.locations.map(fromStored)]
}
/** The location by id; 'legacy' and ones that disappeared (e.g. R2 removed from .env) still resolve, marked missing. */
export async function locationById(payload: Payload, id: string | null | undefined): Promise<Location> {
  const lid = id || unmarkedLocation()
  if (lid === 'legacy') return LEGACY()
  const found = (await allLocations(payload)).find((l) => l.id === lid)
  return found || { id: lid, name: lid === 'env' ? 'Cloudflare R2 (removed from server settings)' : 'Removed storage', kind: 's3', builtIn: false, missing: true }
}
/** Where new uploads go: the chosen one; by default R2 from .env when set (as before), otherwise this server. */
export async function activeLocation(payload: Payload): Promise<Location> {
  const st = await storageSettings(payload)
  const all = await allLocations(payload)
  return all.find((l) => l.id === st.active) || all.find((l) => l.id === 'env') || LOCAL()
}

/** The object's key inside a location. */
export const keyFor = (loc: Location, collection: string, file: string) => (loc.flat ? file : `${collection}/${file}`)
