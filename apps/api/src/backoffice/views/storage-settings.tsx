'use client'
import { useEffect, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { Controller, useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'
import { formatDistanceToNowStrict } from 'date-fns'
import { AlertTriangle, ArrowRightLeft, Check, Cloud, HardDrive, Loader2, MoreHorizontal, Pencil, Plug, Plus, Square, Trash2 } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Badge } from '@/backoffice/components/ui/badge'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Label } from '@/backoffice/components/ui/label'
import { Switch } from '@/backoffice/components/ui/switch'
import { Progress } from '@/backoffice/components/ui/progress'
import { PasswordInput } from '@/backoffice/components/ui/password-input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/backoffice/components/ui/dialog'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/backoffice/components/ui/dropdown-menu'
import {
  AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle,
} from '@/backoffice/components/ui/alert-dialog'
import { STORAGE_PROVIDERS, storageLocationSchema, type StorageLocationForm } from '@/backoffice/lib/forms'
import {
  getStorageMove, removeStorageLocation, saveStorageLocation, setActiveStorage, startStorageMove, stopStorageMove, testStorageLocation,
} from '@/backoffice/actions/storage'
import type { MoveStatus } from '@/storage/move'

type Loc = { id: string; name: string; kind: 'local' | 's3'; builtIn: boolean; missing: boolean; provider: string | null; where: string; publicUrl: string | null }
type Usage = Record<string, { files: number; bytes: number }>

const size = (b: number) => (b >= 1e9 ? (b / 1e9).toFixed(1) + ' GB' : b >= 1e6 ? (b / 1e6).toFixed(1) + ' MB' : b > 0 ? Math.max(1, Math.round(b / 1e3)) + ' KB' : '0 KB')
const providerLabel = (p: string | null) => STORAGE_PROVIDERS.find((x) => x.value === p)?.label || ''

export function StorageView({ locations, editable, active, usage, disk, move: initialMove, canStoreKeys }: {
  locations: Loc[]; editable: StorageLocationForm[]; active: string; usage: Usage; disk: { path: string; total: number; free: number }; move: MoveStatus; canStoreKeys: boolean
}) {
  const router = useRouter()
  const [pending, start] = useTransition()
  const [busy, setBusy] = useState<string | null>(null)
  const [editing, setEditing] = useState<StorageLocationForm | null>(null)
  const [removing, setRemoving] = useState<Loc | null>(null)
  const [switching, setSwitching] = useState<Loc | null>(null)
  const [move, setMove] = useState(initialMove)
  const [deleteOld, setDeleteOld] = useState(true)

  // follow a running move
  useEffect(() => {
    if (!move.running) return
    const t = setInterval(async () => {
      const r = await getStorageMove()
      if (r.ok && r.data) { setMove(r.data); if (!r.data.running) router.refresh() }
    }, 2000)
    return () => clearInterval(t)
  }, [move.running, router])

  const activeLoc = locations.find((l) => l.id === active)
  const gone = new Set(locations.filter((l) => l.missing).map((l) => l.id))
  const stuck = Object.entries(usage).filter(([id]) => gone.has(id)).reduce((t, [, u]) => t + u.files, 0)
  const elsewhere = Object.entries(usage).filter(([id]) => id !== active && !gone.has(id)).reduce((t, [, u]) => ({ files: t.files + u.files, bytes: t.bytes + u.bytes }), { files: 0, bytes: 0 })
  const usedPct = disk.total ? Math.round(((disk.total - disk.free) / disk.total) * 100) : 0
  const lowDisk = disk.total > 0 && disk.free / disk.total < 0.15
  const tooBigForDisk = activeLoc?.kind === 'local' && elsewhere.bytes > disk.free * 0.8

  function act(id: string, fn: () => Promise<{ ok: boolean; error?: string }>, ok: string) {
    setBusy(id)
    start(async () => {
      const r = await fn()
      setBusy(null)
      if (r.ok) { toast.success(ok); router.refresh() } else toast.error(r.error)
    })
  }
  function test(l: Loc) {
    setBusy('test:' + l.id)
    start(async () => {
      const r = await testStorageLocation({ id: l.id })
      setBusy(null)
      if (!r.ok) { toast.error(r.error); return }
      toast.success(`“${l.name}” works: a test file was written, read back and deleted.`)
      if (r.data?.publicOk === false) toast.warning('The public address didn’t serve the test file. Check that the bucket (or its domain) is public, or leave the public address empty.')
    })
  }
  function beginMove() {
    start(async () => {
      const r = await startStorageMove(deleteOld)
      if (r.ok && r.data) { setMove(r.data); toast.success('Moving files. You can leave this page: it continues on the server.') } else if (!r.ok) toast.error(r.error)
    })
  }

  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Storage" description="Where pictures, voice messages and stickers are kept. Changing it affects new uploads; files already stored keep working, and you can move them.">
        <Button onClick={() => setEditing({ lid: null, name: '', provider: 'r2', endpoint: '', region: '', bucket: '', accessKeyId: '', secret: '', publicUrl: '', pathStyle: false })} disabled={!canStoreKeys}>
          <Plus />Add a storage service
        </Button>
      </PageHeader>

      {!canStoreKeys && (
        <div className="flex gap-3 rounded-lg border border-amber-500/40 bg-amber-500/10 p-4 text-sm">
          <AlertTriangle className="mt-0.5 size-4 shrink-0 text-amber-600" />
          <p>CHAT_MASTER_KEY isn’t set on this server, so the keys of a storage service can’t be stored safely. Set it (docs/ENCRYPTION.md) and restart to add one.</p>
        </div>
      )}

      <div className="grid items-start gap-6 xl:grid-cols-[minmax(0,1fr)_360px]">
        <div className="flex min-w-0 flex-col gap-6">
          <Card>
            <CardHeader>
              <CardTitle>Storage places</CardTitle>
              <CardDescription>New uploads go to the one marked “New uploads”. Each file remembers where it is.</CardDescription>
            </CardHeader>
            <CardContent className="grid min-w-0 gap-3">
              {locations.map((l) => {
                const u = usage[l.id] || { files: 0, bytes: 0 }
                const ed = editable.find((e) => e.lid === l.id)
                return (
                  <div key={l.id} className={`flex min-w-0 flex-col gap-3 rounded-lg border p-4 sm:flex-row sm:items-center ${l.id === active ? 'border-primary/50 bg-primary/5' : ''}`}>
                    <div className="flex min-w-0 flex-1 items-start gap-3">
                      {l.kind === 'local' ? <HardDrive className="mt-0.5 size-5 shrink-0 text-muted-foreground" /> : <Cloud className="mt-0.5 size-5 shrink-0 text-muted-foreground" />}
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-1.5 font-medium">
                          {l.name}
                          {l.id === active && <Badge>New uploads</Badge>}
                          {l.provider && !l.builtIn && <Badge variant="secondary">{providerLabel(l.provider)}</Badge>}
                          {l.id === 'env' && <Badge variant="outline">From the server settings</Badge>}
                          {l.missing && <Badge variant="destructive">Not configured</Badge>}
                        </div>
                        {l.where && <p className="break-all text-xs text-muted-foreground">{l.where}</p>}
                        {l.publicUrl && <p className="break-all text-xs text-muted-foreground">Site images load from {l.publicUrl}</p>}
                        <p className="mt-1 text-sm text-muted-foreground">{u.files} file{u.files === 1 ? '' : 's'} · {size(u.bytes)}</p>
                        {l.missing && u.files > 0 && <p className="mt-1 text-sm text-destructive">These files can’t be shown until this storage is configured again.</p>}
                      </div>
                    </div>
                    {!l.missing && (
                      <div className="flex shrink-0 items-center gap-2">
                        {l.id !== active && (
                          <Button variant="outline" size="sm" disabled={pending} onClick={() => setSwitching(l)}>
                            {busy === 'use:' + l.id ? <Loader2 className="animate-spin" /> : <Check />}Use for new uploads
                          </Button>
                        )}
                        <DropdownMenu>
                          <DropdownMenuTrigger asChild><Button variant="ghost" size="icon" aria-label={`More for ${l.name}`}><MoreHorizontal /></Button></DropdownMenuTrigger>
                          <DropdownMenuContent align="end">
                            <DropdownMenuItem onSelect={() => test(l)}><Plug />Test the connection</DropdownMenuItem>
                            {ed && <DropdownMenuItem onSelect={() => setEditing(ed)}><Pencil />Edit</DropdownMenuItem>}
                            {ed && <><DropdownMenuSeparator /><DropdownMenuItem variant="destructive" onSelect={() => setRemoving(l)}><Trash2 />Remove</DropdownMenuItem></>}
                          </DropdownMenuContent>
                        </DropdownMenu>
                      </div>
                    )}
                    {busy === 'test:' + l.id && <Loader2 className="size-4 animate-spin text-muted-foreground" />}
                  </div>
                )
              })}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Move files</CardTitle>
              <CardDescription>
                Copies every file that isn’t in “{activeLoc?.name}” there, checks each copy, then switches it over. Pages keep working during the move.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid gap-4">
              {move.running ? (
                <div className="grid gap-2">
                  <div className="flex items-center justify-between text-sm">
                    <span>Moving to {move.toName}: {move.done + move.skipped + move.failed} of {move.total} · {size(move.bytes)}</span>
                    <Button variant="ghost" size="sm" onClick={() => start(async () => { await stopStorageMove(); toast('Stopping after the current files…') })}><Square />Stop</Button>
                  </div>
                  <Progress value={move.total ? ((move.done + move.skipped + move.failed) / move.total) * 100 : 0} />
                </div>
              ) : elsewhere.files === 0 ? (
                <p className="text-sm text-muted-foreground">All files are in “{activeLoc?.name}”.</p>
              ) : (
                <>
                  <p className="text-sm">{elsewhere.files} file{elsewhere.files === 1 ? '' : 's'} ({size(elsewhere.bytes)}) {elsewhere.files === 1 ? 'is' : 'are'} stored elsewhere.</p>
                  {tooBigForDisk && <p className="text-sm text-destructive">That is more than this server’s disk can comfortably take ({size(disk.free)} free).</p>}
                  <div className="flex items-center gap-3">
                    <Switch id="delete-old" checked={deleteOld} onCheckedChange={setDeleteOld} />
                    <Label htmlFor="delete-old" className="font-normal">Delete the old copies after copying (frees the space; keep them if this is only a test)</Label>
                  </div>
                  <div><Button variant="outline" disabled={pending || tooBigForDisk} onClick={beginMove}><ArrowRightLeft />Move {elsewhere.files} file{elsewhere.files === 1 ? '' : 's'} to {activeLoc?.name}</Button></div>
                </>
              )}
              {stuck > 0 && <p className="text-sm text-destructive">{stuck} file{stuck === 1 ? ' is' : 's are'} in a storage that isn’t configured any more: they can’t be moved until it is set up again.</p>}
              {!move.running && move.finishedAt && (
                <p className="text-sm text-muted-foreground">
                  Last move {formatDistanceToNowStrict(new Date(move.finishedAt), { addSuffix: true })}: {move.done} moved{move.skipped ? `, ${move.skipped} not found` : ''}{move.failed ? `, ${move.failed} failed` : ''}.
                </p>
              )}
              {move.errors.length > 0 && (
                <details className="text-sm">
                  <summary className="cursor-pointer text-muted-foreground">{move.errors.length} message{move.errors.length === 1 ? '' : 's'}</summary>
                  <ul className="mt-2 grid gap-1 font-mono text-xs">{move.errors.map((e, i) => <li key={i} className="break-all">{e}</li>)}</ul>
                </details>
              )}
            </CardContent>
          </Card>
        </div>

        <div className="flex flex-col gap-6">
          <Card>
            <CardHeader>
              <CardTitle>This server’s disk</CardTitle>
              <CardDescription className="break-all">{disk.path}</CardDescription>
            </CardHeader>
            <CardContent className="grid gap-2">
              {disk.total ? (
                <>
                  <Progress value={usedPct} className={lowDisk ? '[&>[data-slot=progress-indicator]]:bg-destructive' : ''} />
                  <p className="text-sm">{size(disk.free)} free of {size(disk.total)} ({usedPct}% used)</p>
                  {lowDisk && <p className="text-sm text-destructive">Less than 15% free. Move files to a storage service, or the site will stop accepting uploads when the disk is full.</p>}
                </>
              ) : <p className="text-sm text-muted-foreground">Unknown</p>}
            </CardContent>
          </Card>
          <Card>
            <CardHeader><CardTitle>Good to know</CardTitle></CardHeader>
            <CardContent className="grid gap-2 text-sm text-muted-foreground">
              <p><span className="font-medium text-foreground">This server</span>: free and fast, but uses the VPS disk, and files are lost with the server unless they are backed up.</p>
              <p><span className="font-medium text-foreground">A storage service</span> (Cloudflare R2, Backblaze B2…): almost unlimited, kept safe by the provider, paid per GB stored.</p>
              <p>Chat pictures and voice messages are always delivered through the site, which checks who may see them. A public address only serves the site’s own images (logos, stickers, wallpapers).</p>
            </CardContent>
          </Card>
        </div>
      </div>

      {editing && <LocationDialog initial={editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); router.refresh() }} />}

      <AlertDialog open={!!switching} onOpenChange={(o) => !o && setSwitching(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Send new uploads to “{switching?.name}”?</AlertDialogTitle>
            <AlertDialogDescription>
              It’s tested first. Files already stored stay where they are and keep working; use “Move files” afterwards to bring them over.
              {switching?.kind === 'local' && ' This server’s disk must then be backed up, or files are lost with the server.'}
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={() => { const l = switching; setSwitching(null); if (l) act('use:' + l.id, () => setActiveStorage(l.id), `New uploads now go to “${l.name}”`) }}>Use it</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <AlertDialog open={!!removing} onOpenChange={(o) => !o && setRemoving(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Remove “{removing?.name}”?</AlertDialogTitle>
            <AlertDialogDescription>Only its settings are removed (it must hold no files). The bucket and anything else in it are not touched.</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={() => { const l = removing; setRemoving(null); if (l) act('rm:' + l.id, () => removeStorageLocation(l.id), 'Removed') }}>Remove</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  )
}

function LocationDialog({ initial, onClose, onSaved }: { initial: StorageLocationForm; onClose: () => void; onSaved: () => void }) {
  const [pending, start] = useTransition()
  const [testing, setTesting] = useState(false)
  const isNew = !initial.lid
  const { register, control, handleSubmit, formState: { errors: e }, getValues, trigger } = useForm<StorageLocationForm>({ resolver: zodResolver(storageLocationSchema), defaultValues: initial })
  const provider = useWatch({ control, name: 'provider' })
  const p = STORAGE_PROVIDERS.find((x) => x.value === provider) || STORAGE_PROVIDERS[0]

  async function test() {
    if (!(await trigger())) return
    setTesting(true)
    const r = await testStorageLocation(getValues())
    setTesting(false)
    if (!r.ok) { toast.error(r.error); return }
    toast.success('It works: a test file was written, read back and deleted.')
    if (r.data?.publicOk === false) toast.warning('The public address didn’t serve the test file. Leave it empty unless the bucket is public.')
  }
  function save(d: StorageLocationForm) {
    start(async () => {
      const r = await saveStorageLocation(d)
      if (r.ok) { toast.success(isNew ? 'Storage service added. Choose “Use for new uploads” to send files there.' : 'Saved'); onSaved() } else toast.error(r.error)
    })
  }
  const field = (name: keyof StorageLocationForm, label: string, opts: { placeholder?: string; hint?: string } = {}) => (
    <div className="grid gap-1.5">
      <Label htmlFor={'st-' + name}>{label}</Label>
      <Input id={'st-' + name} placeholder={opts.placeholder} autoComplete="off" spellCheck={false} aria-invalid={!!e[name]} {...register(name)} />
      {e[name] ? <p className="text-xs text-destructive">{e[name]?.message}</p> : opts.hint && <p className="text-xs text-muted-foreground">{opts.hint}</p>}
    </div>
  )

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-lg">
        <form onSubmit={handleSubmit(save)} noValidate className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{isNew ? 'Add a storage service' : `Edit “${initial.name}”`}</DialogTitle>
            <DialogDescription>{p.hint} It’s tested before it’s saved.</DialogDescription>
          </DialogHeader>
          <div className="grid gap-1.5">
            <Label>Service</Label>
            <Controller control={control} name="provider" render={({ field: f }) => (
              <Select value={f.value} onValueChange={f.onChange}>
                <SelectTrigger aria-label="Service"><SelectValue /></SelectTrigger>
                <SelectContent>{STORAGE_PROVIDERS.map((x) => <SelectItem key={x.value} value={x.value}>{x.label}</SelectItem>)}</SelectContent>
              </Select>
            )} />
          </div>
          {field('name', 'Name in the back office', { placeholder: `${p.label} – OddsClub` })}
          {field('endpoint', 'Endpoint (S3 address)', { placeholder: p.endpoint })}
          <div className="grid gap-4 sm:grid-cols-2">
            {field('region', 'Region', { placeholder: p.region })}
            {field('bucket', 'Bucket')}
          </div>
          {field('accessKeyId', provider === 'b2' ? 'Key ID' : 'Access key ID')}
          <div className="grid gap-1.5">
            <Label htmlFor="st-secret">{provider === 'b2' ? 'Application key' : 'Secret access key'}</Label>
            <PasswordInput id="st-secret" autoComplete="new-password" placeholder={isNew ? '' : 'Saved – leave empty to keep it'} {...register('secret')} />
            <p className="text-xs text-muted-foreground">Stored encrypted; never shown again.</p>
          </div>
          {field('publicUrl', 'Public address (optional)', { placeholder: 'https://media.yourdomain.com', hint: 'Only if the bucket is public or has its own domain: the site’s images then load from there (faster). Chat files always go through the site.' })}
          <div className="flex items-center gap-3">
            <Controller control={control} name="pathStyle" render={({ field: f }) => <Switch id="st-path" checked={f.value} onCheckedChange={f.onChange} />} />
            <Label htmlFor="st-path" className="font-normal">Path-style addresses (only if the service asks for it, e.g. MinIO)</Label>
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={test} disabled={testing || pending}>{testing ? <Loader2 className="animate-spin" /> : <Plug />}Test</Button>
            <Button type="submit" disabled={pending || testing}>{pending ? <Loader2 className="animate-spin" /> : <Check />}{isNew ? 'Test and add' : 'Test and save'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
