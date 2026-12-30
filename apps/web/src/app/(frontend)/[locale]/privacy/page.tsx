import type { Metadata } from 'next'
import { legalMetadata, LegalPage } from '@/legal/legal-page'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string }> }

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  return legalMetadata('privacy', (await params).locale)
}

export default async function Page({ params }: Params) {
  return <LegalPage page="privacy" locale={(await params).locale} />
}
