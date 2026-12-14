'use client'
import { useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { Controller, useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'
import { formatDistanceToNowStrict } from 'date-fns'
import { AlertTriangle, Check, CheckCircle2, Loader2, Send, Trash2 } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Label } from '@/backoffice/components/ui/label'
import { Switch } from '@/backoffice/components/ui/switch'
import { PasswordInput } from '@/backoffice/components/ui/password-input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import {
  AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle,
} from '@/backoffice/components/ui/alert-dialog'
import { emailSettingsSchema, type EmailSettingsForm } from '@/backoffice/lib/forms'
import { clearEmailSettings, saveEmailSettings, testEmailSettings } from '@/backoffice/actions/email'

type Status = {
  source: 'backoffice' | 'env' | null; envHost: string | null; enabled: boolean; packageOk: boolean; keyOk: boolean; testMode: boolean
  lastOkAt: string | null; lastError: string | null; lastErrorAt: string | null
}
const ago = (d: string) => formatDistanceToNowStrict(new Date(d), { addSuffix: true })

export function EmailView({ initial, hasPassword, status, myEmail }: { initial: EmailSettingsForm; hasPassword: boolean; status: Status; myEmail: string }) {
  const router = useRouter()
  const [pending, start] = useTransition()
  const [testing, setTesting] = useState(false)
  const [testTo, setTestTo] = useState(myEmail)
  const [clearing, setClearing] = useState(false)
  const { register, control, handleSubmit, formState: { errors: e }, getValues, trigger, setValue } = useForm<EmailSettingsForm>({ resolver: zodResolver(emailSettingsSchema), defaultValues: initial })

  async function test() {
    if (!(await trigger())) return
    setTesting(true)
    const r = await testEmailSettings(getValues(), testTo)
    setTesting(false)
    if (r.ok) toast.success(`Test email sent to ${r.data?.to}. Check that inbox (and its spam folder).`)
    else toast.error(r.error)
  }
  function save(d: EmailSettingsForm) {
    start(async () => {
      const r = await saveEmailSettings(d)
      if (r.ok) { toast.success('Saved. Sign-in codes are sent with these settings from now on.'); setValue('password', ''); router.refresh() } else toast.error(r.error)
    })
  }
  const field = (name: 'host' | 'user' | 'fromName' | 'fromAddress' | 'replyTo', label: string, opts: { placeholder?: string; hint?: string; type?: string } = {}) => (
    <div className="grid gap-1.5">
      <Label htmlFor={'em-' + name}>{label}</Label>
      <Input id={'em-' + name} type={opts.type || 'text'} placeholder={opts.placeholder} autoComplete="off" spellCheck={false} aria-invalid={!!e[name]} {...register(name)} />
      {e[name] ? <p className="text-xs text-destructive">{e[name]?.message}</p> : opts.hint && <p className="text-xs text-muted-foreground">{opts.hint}</p>}
    </div>
  )

  const working = status.packageOk && status.source && status.enabled
  return (
    <div className="grid gap-6">
      <PageHeader title="Email" description="The server that sends sign-in codes and security notices. Changes apply at once." />

      <Card>
        <CardHeader><CardTitle>Status</CardTitle></CardHeader>
        <CardContent className="grid gap-2 text-sm">
          {status.testMode && <p className="flex items-center gap-2 text-amber-600"><AlertTriangle className="size-4" />Test mode (MAIL_TEST=on): emails are kept on the server, not sent.</p>}
          {!status.packageOk && <p className="flex items-center gap-2 text-destructive"><AlertTriangle className="size-4" />The email package isn’t installed on the server: run <code>pnpm --filter @oddsclub/api add nodemailer</code>, then deploy again.</p>}
          {!status.keyOk && <p className="flex items-center gap-2 text-destructive"><AlertTriangle className="size-4" />The server has no CHAT_MASTER_KEY: a password can’t be stored here.</p>}
          {status.source === null && <p className="flex items-center gap-2 text-destructive"><AlertTriangle className="size-4" />No email server is set: new members can’t get a sign-in code by email.</p>}
          {status.source === 'env' && <p className="text-muted-foreground">Using the server’s settings file (.env): {status.envHost}. Fill in the form below to use these settings instead.</p>}
          {status.source === 'backoffice' && !status.enabled && <p className="flex items-center gap-2 text-amber-600"><AlertTriangle className="size-4" />Email is turned off.</p>}
          {working && <p className="flex items-center gap-2 text-emerald-600"><CheckCircle2 className="size-4" />Email is set up.</p>}
          {status.lastOkAt && <p className="text-muted-foreground">Last email sent {ago(status.lastOkAt)}.</p>}
          {status.lastError && status.lastErrorAt && <p className="text-destructive">Last failure {ago(status.lastErrorAt)}: {status.lastError}</p>}
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>SMTP server</CardTitle>
          <CardDescription>From your email provider (Gmail / Google Workspace, Brevo, Mailgun, your host…). Saving first checks that the server accepts the sign-in.</CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSubmit(save)} noValidate className="grid max-w-xl gap-4">
            <div className="flex items-center gap-3">
              <Controller control={control} name="enabled" render={({ field: f }) => <Switch id="em-enabled" checked={f.value} onCheckedChange={f.onChange} />} />
              <Label htmlFor="em-enabled" className="font-normal">Send emails</Label>
            </div>
            {field('host', 'SMTP server', { placeholder: 'smtp.example.com' })}
            <div className="grid gap-4 sm:grid-cols-2">
              <div className="grid gap-1.5">
                <Label htmlFor="em-port">Port</Label>
                <Input id="em-port" type="number" inputMode="numeric" aria-invalid={!!e.port} {...register('port', { valueAsNumber: true })} />
                {e.port && <p className="text-xs text-destructive">{e.port.message}</p>}
              </div>
              <div className="grid gap-1.5">
                <Label>Security</Label>
                <Controller control={control} name="security" render={({ field: f }) => (
                  <Select value={f.value} onValueChange={(v) => { f.onChange(v); if (v === 'ssl') setValue('port', 465); else if (v === 'starttls') setValue('port', 587) }}>
                    <SelectTrigger aria-label="Security"><SelectValue /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="starttls">STARTTLS (usually port 587)</SelectItem>
                      <SelectItem value="ssl">SSL / TLS (usually port 465)</SelectItem>
                      <SelectItem value="none">None (not recommended)</SelectItem>
                    </SelectContent>
                  </Select>
                )} />
              </div>
            </div>
            {field('user', 'User name', { hint: 'Often the full email address of the sending account.' })}
            <div className="grid gap-1.5">
              <Label htmlFor="em-password">Password</Label>
              <PasswordInput id="em-password" autoComplete="new-password" placeholder={hasPassword ? 'Saved – leave empty to keep it' : ''} {...register('password')} />
              <p className="text-xs text-muted-foreground">Stored encrypted; never shown again. Gmail needs an app password, not your normal one.</p>
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              {field('fromName', 'Sender name', { placeholder: 'OddsClub' })}
              {field('fromAddress', 'Sender address', { placeholder: 'no-reply@yourdomain.com', type: 'email' })}
            </div>
            {field('replyTo', 'Reply-to address (optional)', { type: 'email' })}

            <div className="grid gap-1.5 rounded-md border p-3">
              <Label htmlFor="em-test">Send a test email to</Label>
              <div className="flex flex-wrap gap-2">
                <Input id="em-test" type="email" className="max-w-xs" value={testTo} onChange={(ev) => setTestTo(ev.target.value)} />
                <Button type="button" variant="outline" onClick={test} disabled={testing || pending}>{testing ? <Loader2 className="animate-spin" /> : <Send />}Send test</Button>
              </div>
              <p className="text-xs text-muted-foreground">Uses the settings in this form (not yet saved).</p>
            </div>

            <div className="flex flex-wrap gap-2">
              <Button type="submit" disabled={pending || testing}>{pending ? <Loader2 className="animate-spin" /> : <Check />}Check and save</Button>
              {status.source === 'backoffice' && <Button type="button" variant="ghost" onClick={() => setClearing(true)} disabled={pending}><Trash2 />Remove these settings</Button>}
            </div>
          </form>
        </CardContent>
      </Card>

      <AlertDialog open={clearing} onOpenChange={setClearing}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Remove the email settings?</AlertDialogTitle>
            <AlertDialogDescription>The server’s settings file (.env) is used instead, if it has SMTP settings; otherwise no email is sent and new members can’t sign up.</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={() => start(async () => { const r = await clearEmailSettings(); if (r.ok) { toast.success('Removed'); router.refresh() } else toast.error(r.error) })}>Remove</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  )
}
