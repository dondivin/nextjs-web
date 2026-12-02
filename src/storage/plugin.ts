/*
 * Uploads (media, chat pictures, voice messages, personal stickers) go through one storage adapter that decides at run time:
 * new files → the active location (back office → Settings → Storage); existing files → the location recorded on them.
 * No restart needed when the setting changes. Guide: docs/STORAGE.md.
 */
import { Readable } from 'stream'
import type { CollectionAfterReadHook, CollectionSlug, Config, Field, Plugin } from 'payload'
import { getRangeRequestInfo, isXmlMimeType, UPLOAD_CONTENT_SECURITY_POLICY } from 'payload/internal'
import { cloudStoragePlugin } from '@payloadcms/plugin-cloud-storage'
import type { Adapter } from '@payloadcms/plugin-cloud-storage/types'
import { activeLocation, keyFor, locationById, UPLOAD_COLLECTIONS } from './locations'
import { driverFor } from './drivers'

type Doc = { id?: string | number; filename?: string | null; mimeType?: string | null; storageLocation?: string | null; url?: string | null }

let lastLog = 0
const complain = (payload: { logger: { error: (o: object) => void } }, err: unknown, msg: string) => {
  if (Date.now() - lastLog < 10_000) return
  lastLog = Date.now()
  payload.logger.error({ err, msg: '[storage] ' + msg })
}

/** Records where the file went. Set when a file is uploaded (create or replace); otherwise kept. */
const locationField: Field = {
  name: 'storageLocation',
  type: 'text',
  index: true,
  admin: { hidden: true, readOnly: true },
  hooks: {
    beforeChange: [
      async ({ value, originalDoc, req }) => (req.file ? (await activeLocation(req.payload)).id : (value ?? (originalDoc as Doc | undefined)?.storageLocation ?? null)),
    ],
  },
}

const routed: Adapter = ({ collection }) => ({
  name: 'oddsclub-routed',
  fields: [locationField],
  async handleUpload({ data, file, req, storageFilePath }) {
    const loc = await locationById(req.payload, (data as Doc).storageLocation || (await activeLocation(req.payload)).id)
    try {
      await driverFor(loc).put(keyFor(loc, collection.slug, storageFilePath), file.tempFilePath || file.buffer, file.mimeType)
    } catch (err) {
      // the record was saved just before (MongoDB without transactions keeps it): a new one without its file goes again,
      // so nothing points to a file that isn't there. (A replaced file keeps the error: the old copy is still stored.)
      const d = data as Doc & { createdAt?: string; updatedAt?: string }
      if (d.id != null && d.createdAt && d.createdAt === d.updatedAt) {
        await req.payload.db.deleteOne({ collection: collection.slug as CollectionSlug, req, where: { id: { equals: d.id } } }).catch((e) => complain(req.payload, e, 'removing the record of a failed upload failed'))
      }
      lastLog = 0; complain(req.payload, err, `storing ${collection.slug}/${storageFilePath} in “${loc.name}” failed`)
      throw err
    }
  },
  async handleDelete({ doc, req, storageFilePath }) {
    const loc = await locationById(req.payload, (doc as Doc).storageLocation)
    if (loc.missing) return   // nowhere to delete from (the location was removed): the record goes, the file stays where it was
    await driverFor(loc).remove(keyFor(loc, collection.slug, storageFilePath))
  },
  async staticHandler(req, { doc: found, headers: extra, params: { filename } }) {
    try {
      // (collections readable by anyone don't pass the document: look it up)
      const doc = (found && typeof found === 'object' ? found : await req.payload.db.findOne({ collection: collection.slug as CollectionSlug, req, where: { filename: { equals: filename } } })) as Doc | null
      if (!doc) return new Response('Not found', { status: 404 })
      const loc = await locationById(req.payload, doc.storageLocation)
      const d = driverFor(loc), key = keyFor(loc, collection.slug, filename)
      const head = await d.head(key)
      if (!head) { complain(req.payload, null, `${collection.slug}/${filename} not found in “${loc.name}”`); return new Response('Not found', { status: 404 }) }
      const range = getRangeRequestInfo({ fileSize: head.size, rangeHeader: req.headers.get('range') })
      const headers = new Headers(extra || undefined)
      for (const [k, v] of Object.entries(range.headers)) headers.set(k, v)
      if (range.type === 'invalid') return new Response(null, { status: range.status, headers })
      const type = doc.mimeType || head.type || 'application/octet-stream'
      headers.set('Content-Type', type)
      headers.set('X-Content-Type-Options', 'nosniff')
      if (isXmlMimeType(type)) headers.set('Content-Security-Policy', UPLOAD_CONTENT_SECURITY_POLICY)
      // public site images may be cached by everyone; chat files only by the viewer's own browser
      headers.set('Cache-Control', collection.slug === 'media' ? 'public, max-age=86400' : 'private, max-age=3600')
      if (head.etag) {
        headers.set('ETag', head.etag)
        if (req.headers.get('if-none-match') === head.etag) return new Response(null, { status: 304, headers })
      }
      const stream = await d.read(key, range.type === 'partial' ? { start: range.rangeStart as number, end: range.rangeEnd as number } : undefined)
      if (!stream) return new Response('Not found', { status: 404 })
      req.signal?.addEventListener('abort', () => stream.destroy())
      stream.on('error', (err) => complain(req.payload, err, `reading ${key} from “${loc.name}” failed`))
      return new Response(Readable.toWeb(stream) as ReadableStream, { status: range.status, headers })
    } catch (err) {
      complain(req.payload, err, `${collection.slug}/${filename} could not be read`)
      return new Response('Storage unavailable', { status: 503 })
    }
  },
})

/** Public site images stored where a public address is set (CDN, bucket domain) load from there instead of through the site. */
const publicUrl: CollectionAfterReadHook = async ({ doc, req }) => {
  const d = doc as Doc
  if (!d?.filename || !d.url) return doc
  const loc = await locationById(req.payload, d.storageLocation)
  if (loc.publicUrl && !loc.missing) d.url = `${loc.publicUrl}/${keyFor(loc, 'media', d.filename).split('/').map(encodeURIComponent).join('/')}`
  return doc
}

export function routedStorage(): Plugin {
  return (incoming: Config) => {
    const config = cloudStoragePlugin({
      collections: Object.fromEntries(UPLOAD_COLLECTIONS.map((slug) => [slug, { adapter: routed }])),
    })(incoming) as Config
    return {
      ...config,
      collections: (config.collections || []).map((c) => (c.slug === 'media' ? { ...c, hooks: { ...c.hooks, afterRead: [...(c.hooks?.afterRead || []), publicUrl] } } : c)),
    }
  }
}
