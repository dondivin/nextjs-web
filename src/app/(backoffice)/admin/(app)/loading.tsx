'use client'
import { usePathname } from 'next/navigation'
import { DashboardSkeleton, FormPageSkeleton, TablePageSkeleton } from '@/backoffice/components/page-skeletons'

/*
 * Shown at once when moving to another back-office page, while the server loads it (Next.js loading convention): the
 * click navigates straight away instead of seeming stuck. The sidebar / top bar stay (shared layout); only the page
 * area shows a placeholder shaped like the page that's coming.
 */
const FORM = /^\/admin\/(settings(\/.*)?|biography|profile|account|partners\/[^/]+|members\/[^/]+|groups\/[^/]+)$/

export default function Loading() {
  const path = (usePathname() || '').replace(/\/+$/, '')
  if (path === '/admin') return <DashboardSkeleton />
  if (FORM.test(path)) return <FormPageSkeleton />
  return <TablePageSkeleton />
}
