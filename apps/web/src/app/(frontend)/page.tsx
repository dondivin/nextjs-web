import { redirect } from 'next/navigation'
import { bestLocale } from '@/lib/best-locale'

export const dynamic = 'force-dynamic'

/** "/" → the visitor's saved language, else the browser's language, else the default language. */
export default async function Root() {
  redirect('/' + (await bestLocale()))
}
