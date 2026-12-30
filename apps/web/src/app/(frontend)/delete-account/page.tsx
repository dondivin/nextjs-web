import { redirect } from 'next/navigation'
import { bestLocale } from '@/lib/best-locale'

export const dynamic = 'force-dynamic'

/** /delete-account: the address given to the stores → the page in the visitor's language. */
export default async function Page() {
  redirect('/' + (await bestLocale()) + '/delete-account')
}
