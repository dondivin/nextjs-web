import { Skeleton } from '@/backoffice/components/ui/skeleton'

/*
 * Placeholders shown at once while a back-office page loads (app/(backoffice)/admin/(app)/loading.tsx), shaped like
 * the real pages so nothing jumps when the content arrives: the page header, then a table / a form / dashboard cards.
 */

function Header({ actions = 1 }: { actions?: number }) {
  return (
    <div className="mb-6 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
      <div className="grid gap-2">
        <Skeleton className="h-7 w-48" />
        <Skeleton className="h-4 w-80 max-w-[70vw]" />
      </div>
      <div className="flex gap-2">{Array.from({ length: actions }, (_, i) => <Skeleton key={i} className="h-9 w-28" />)}</div>
    </div>
  )
}

function Busy({ children }: { children: React.ReactNode }) {
  return (
    <div role="status" aria-live="polite" aria-busy="true">
      <span className="sr-only">Loading…</span>
      {children}
    </div>
  )
}

/** Lists (members, matches, partners, translations…): search bar + table rows. */
export function TablePageSkeleton({ rows = 8 }: { rows?: number }) {
  return (
    <Busy>
      <Header />
      <div className="mb-4 flex gap-2"><Skeleton className="h-9 w-72 max-w-full" /><Skeleton className="h-9 w-24" /></div>
      <div className="overflow-hidden rounded-lg border">
        <div className="flex gap-4 border-b bg-muted/40 px-4 py-3">
          <Skeleton className="h-4 w-40" /><Skeleton className="h-4 w-24" /><Skeleton className="ml-auto h-4 w-20" />
        </div>
        {Array.from({ length: rows }, (_, i) => (
          <div key={i} className="flex items-center gap-4 border-b px-4 py-3 last:border-0">
            <Skeleton className="size-8 shrink-0 rounded-full" />
            <div className="grid flex-1 gap-1.5"><Skeleton className="h-4 w-1/3 min-w-32" /><Skeleton className="h-3 w-1/4 min-w-24" /></div>
            <Skeleton className="hidden h-4 w-24 sm:block" />
            <Skeleton className="h-5 w-10 rounded-full" />
          </div>
        ))}
      </div>
    </Busy>
  )
}

/** Settings and detail pages (site / chat settings, biography, a partner, a member…): cards of fields. */
export function FormPageSkeleton({ cards = 3 }: { cards?: number }) {
  return (
    <Busy>
      <Header />
      <div className="flex flex-col gap-6">
        {Array.from({ length: cards }, (_, c) => (
          <div key={c} className="rounded-xl border p-6">
            <Skeleton className="h-5 w-40" />
            <Skeleton className="mt-2 h-4 w-72 max-w-full" />
            <div className="mt-6 grid gap-5 sm:grid-cols-2">
              {Array.from({ length: c === 0 ? 4 : 2 }, (_, i) => (
                <div key={i} className="grid gap-2"><Skeleton className="h-4 w-24" /><Skeleton className="h-9 w-full" /></div>
              ))}
            </div>
          </div>
        ))}
      </div>
    </Busy>
  )
}

/** The dashboard: stat cards, a chart, lists. */
export function DashboardSkeleton() {
  return (
    <Busy>
      <Header actions={0} />
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {Array.from({ length: 4 }, (_, i) => (
          <div key={i} className="rounded-xl border p-5"><Skeleton className="h-4 w-24" /><Skeleton className="mt-3 h-8 w-16" /><Skeleton className="mt-2 h-3 w-32" /></div>
        ))}
      </div>
      <div className="mt-6 grid gap-4 lg:grid-cols-3">
        <div className="rounded-xl border p-5 lg:col-span-2"><Skeleton className="h-5 w-40" /><Skeleton className="mt-4 h-56 w-full" /></div>
        <div className="rounded-xl border p-5">
          <Skeleton className="h-5 w-32" />
          {Array.from({ length: 5 }, (_, i) => <div key={i} className="mt-4 flex items-center gap-3"><Skeleton className="size-8 rounded-full" /><Skeleton className="h-4 flex-1" /></div>)}
        </div>
      </div>
    </Busy>
  )
}
