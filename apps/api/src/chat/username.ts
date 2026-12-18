import type { Payload } from 'payload'

/**
 * @usernames: what people search for to find each other (Telegram's way). 3 to 20 characters: lowercase letters,
 * numbers and "_", starting with a letter. Kept without the "@", unique (checked here, case-insensitive since they are
 * lowercase).
 */
export const USERNAME = /^[a-z][a-z0-9_]{2,19}$/

/** what was typed → the stored form ("@Ana_B " → "ana_b"), or null when it can't be one */
export function cleanUsername(raw: unknown): string | null {
  const v = String(raw ?? '').trim().replace(/^@+/, '').toLowerCase()
  return USERNAME.test(v) ? v : null
}

/** taken by someone else? */
export async function usernameTaken(payload: Payload, name: string, me?: string): Promise<boolean> {
  const res = await payload.find({ collection: 'members', where: { username: { equals: name } }, limit: 2, depth: 0, overrideAccess: true, select: { username: true } })
  return res.docs.some((d) => String(d.id) !== me)
}

/** a free username made from a display name ("Ana Bello" → "ana_bello", then "ana_bello2"…) */
export async function suggestUsername(payload: Payload, displayName: string, me?: string): Promise<string> {
  const ascii = displayName.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  let base = ascii.replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '').replace(/^[0-9_]+/, '')
  if (base.length < 3) base = (base + '_user').replace(/^_+/, '')
  base = base.slice(0, 16)
  for (let i = 0; i < 50; i++) {
    const name = i === 0 ? base : `${base}${i + 1}`
    if (!(await usernameTaken(payload, name, me))) return name
  }
  return `${base.slice(0, 12)}${Math.floor(1000 + Math.random() * 9000)}`
}
