/*
 * Reading and writing files in one location: this server's disk, or any S3-compatible service.
 * Keys are relative ("media/logo.png"); a local key can never leave its folder.
 */
import { createReadStream } from 'fs'
import fs from 'fs/promises'
import path from 'path'
import { Readable } from 'stream'
import { S3Client, PutObjectCommand, GetObjectCommand, HeadObjectCommand, DeleteObjectCommand } from '@aws-sdk/client-s3'
import type { Location } from './locations'

export type Head = { size: number; etag?: string; type?: string }
export type Range = { start: number; end: number }
export type Driver = {
  put(key: string, body: Buffer | string, mime: string): Promise<void>   // string = path of a temporary file
  head(key: string): Promise<Head | null>
  read(key: string, range?: Range): Promise<Readable | null>
  remove(key: string): Promise<void>
}

export class StorageError extends Error {}

function local(root: string): Driver {
  const at = (key: string) => {
    const p = path.resolve(root, key)
    if (!p.startsWith(path.resolve(root) + path.sep)) throw new StorageError('Invalid file name')
    return p
  }
  return {
    async put(key, body) {
      const p = at(key)
      await fs.mkdir(path.dirname(p), { recursive: true })
      const tmp = `${p}.${process.pid}.${Date.now()}.part`
      if (typeof body === 'string') await fs.copyFile(body, tmp)
      else await fs.writeFile(tmp, body)
      await fs.rename(tmp, p)   // never a half-written file under the real name
    },
    async head(key) {
      try { const s = await fs.stat(at(key)); return s.isFile() ? { size: s.size, etag: `"${s.size.toString(16)}-${Math.floor(s.mtimeMs).toString(16)}"` } : null }
      catch (e) { if ((e as NodeJS.ErrnoException).code === 'ENOENT') return null; throw e }
    },
    async read(key, range) {
      const p = at(key)
      try { await fs.access(p) } catch { return null }
      return createReadStream(p, range ? { start: range.start, end: range.end } : undefined)
    },
    async remove(key) { await fs.rm(at(key), { force: true }) },
  }
}

const clients = new Map<string, S3Client>()
function s3(loc: Location): Driver {
  if (!loc.endpoint || !loc.bucket || !loc.accessKeyId || !loc.secret) throw new StorageError(`“${loc.name}” is missing its address, bucket or keys`)
  const sig = [loc.endpoint, loc.region, loc.accessKeyId, loc.secret, loc.pathStyle].join('|')
  let client = clients.get(sig)
  if (!client) {
    client = new S3Client({
      endpoint: loc.endpoint, region: loc.region || 'auto', forcePathStyle: !!loc.pathStyle,
      credentials: { accessKeyId: loc.accessKeyId, secretAccessKey: loc.secret },
      // only checksums the operation needs: Backblaze, R2 and others reject the newer default ones
      requestChecksumCalculation: 'WHEN_REQUIRED', responseChecksumValidation: 'WHEN_REQUIRED',
      // a service that stops answering must not hang pages and uploads: 5 s to connect, 10 s without any data = give up (a big upload keeps sending, so it is not cut)
      requestHandler: { connectionTimeout: 5000, requestTimeout: 10000, throwOnRequestTimeout: true },
      maxAttempts: 2,
    })
    clients.set(sig, client)
  }
  const c = client, Bucket = loc.bucket
  const notFound = (e: unknown) => { const x = e as { name?: string; $metadata?: { httpStatusCode?: number } }; return x?.name === 'NoSuchKey' || x?.name === 'NotFound' || x?.$metadata?.httpStatusCode === 404 }
  return {
    async put(key, body, mime) {
      const data = typeof body === 'string' ? await fs.readFile(body) : body
      await c.send(new PutObjectCommand({ Bucket, Key: key, Body: data, ContentType: mime, ContentLength: data.length }))
    },
    async head(key) {
      try { const h = await c.send(new HeadObjectCommand({ Bucket, Key: key })); return { size: Number(h.ContentLength) || 0, etag: h.ETag, type: h.ContentType } }
      catch (e) { if (notFound(e)) return null; throw e }
    },
    async read(key, range) {
      try {
        const o = await c.send(new GetObjectCommand({ Bucket, Key: key, Range: range ? `bytes=${range.start}-${range.end}` : undefined }))
        return (o.Body as Readable) || null
      } catch (e) { if (notFound(e)) return null; throw e }
    },
    async remove(key) { await c.send(new DeleteObjectCommand({ Bucket, Key: key })) },
  }
}

export function driverFor(loc: Location): Driver {
  if (loc.missing) throw new StorageError(`“${loc.name}” is not configured any more`)
  return loc.kind === 'local' ? local(loc.root as string) : s3(loc)
}

/** The same physical place (then a move only re-labels, never deletes). */
export const samePlace = (a: Location, b: Location) =>
  a.kind === b.kind && (a.kind === 'local' ? path.resolve(a.root || '') === path.resolve(b.root || '') && !!a.flat === !!b.flat : a.endpoint === b.endpoint && a.bucket === b.bucket && !!a.flat === !!b.flat)

/** Read a whole object (moves, checks). */
export async function readAll(d: Driver, key: string): Promise<Buffer | null> {
  const s = await d.read(key)
  if (!s) return null
  const chunks: Buffer[] = []
  for await (const c of s) chunks.push(Buffer.from(c))
  return Buffer.concat(chunks)
}
