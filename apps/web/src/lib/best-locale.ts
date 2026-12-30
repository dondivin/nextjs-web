import { cookies, headers } from 'next/headers'
import { getLanguages } from '@/web/api'

/** The visitor's saved language, else the browser's, else the default one (pages whose address names no language). */
export async function bestLocale(): Promise<string> {
  const languages = await getLanguages()
  const codes = languages.map((l) => l.code)
  const saved = (await cookies()).get('oc_locale')?.value
  if (saved && codes.includes(saved)) return saved
  const accept = (await headers()).get('accept-language') || ''
  for (const part of accept.split(',')) {
    const tag = part.split(';')[0].trim().toLowerCase()
    if (codes.includes(tag)) return tag
    const base = tag.split('-')[0]
    if (codes.includes(base)) return base
  }
  return languages.find((l) => l.isDefault)?.code || codes[0] || 'en'
}
