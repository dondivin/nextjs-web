'use client'
import { useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { Controller, useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'
import { formatDistanceToNowStrict } from 'date-fns'
import { Check, Eraser, Forward, ImageIcon, Loader2, Mic } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from '@/backoffice/components/ui/card'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Label } from '@/backoffice/components/ui/label'
import { Switch } from '@/backoffice/components/ui/switch'
import { Textarea } from '@/backoffice/components/ui/textarea'
import { chatSchema, type ChatForm } from '@/backoffice/lib/forms'
import { runMediaCleanupNow, saveChatSettings } from '@/backoffice/actions/content'

type Usage = { count: number; bytes: number; oldest: string | null }
const mb = (b: number) => (b >= 1048576 ? (b / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(b / 1024)) + ' KB')

export function ChatSettingsView({
  initial,
  updatedAt,
  usage,
}: {
  initial: ChatForm
  updatedAt: string | null
  usage?: { pictures: Usage; voices: Usage }
}) {
  const router = useRouter()
  const [pending, start] = useTransition()
  const { register, control, handleSubmit, formState, reset } = useForm<ChatForm>({
    resolver: zodResolver(chatSchema),
    defaultValues: initial,
  })
  const words = useWatch({ control, name: 'bannedWords' }) || ''
  const days = useWatch({ control, name: 'mediaRetentionDays' })
  const [cleaning, startClean] = useTransition()
  const wordCount = new Set(
    words
      .split(/[\n,]+/)
      .map((w) => w.trim())
      .filter(Boolean),
  ).size
  const e = formState.errors

  function onSubmit(d: ChatForm) {
    start(async () => {
      const r = await saveChatSettings(d)
      if (r.ok) {
        toast.success('Saved. Open chats use the new settings for new messages.')
        reset(d)
        router.refresh()
      } else toast.error(r.error)
    })
  }

  return (
    <form
      onSubmit={handleSubmit(onSubmit, () => toast.error('Some fields need fixing'))}
      className="flex flex-col gap-6"
      noValidate
    >
      <PageHeader
        title="Chat settings"
        description={
          formState.isDirty
            ? 'Unsaved changes'
            : updatedAt
              ? `Saved ${formatDistanceToNowStrict(new Date(updatedAt), { addSuffix: true })}`
              : 'Limits and banned words for the community chat.'
        }
      >
        <Button type="submit" disabled={pending || !formState.isDirty}>
          {pending ? <Loader2 className="animate-spin" /> : <Check />}Save changes
        </Button>
      </PageHeader>

      <div className="grid items-start gap-6">
        <div className="flex max-w-2xl min-w-0 flex-col gap-6">
          <Card>
            <CardHeader>
              <CardTitle>Limits</CardTitle>
              <CardDescription>
                Apply to members. The partner team is never slowed down.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid gap-4 sm:grid-cols-2 xl:grid-cols-1">
              <div className="grid gap-2">
                <Label htmlFor="slow">Slow mode (seconds between messages)</Label>
                <Input
                  id="slow"
                  type="number"
                  min={0}
                  max={120}
                  inputMode="numeric"
                  aria-invalid={!!e.slowModeSeconds}
                  {...register('slowModeSeconds', { valueAsNumber: true })}
                />
                {e.slowModeSeconds ? (
                  <p className="text-xs text-destructive">{e.slowModeSeconds.message}</p>
                ) : (
                  <p className="text-xs text-muted-foreground">0 turns slow mode off.</p>
                )}
              </div>
              <div className="grid gap-2">
                <Label htmlFor="maxlen">Longest message (characters)</Label>
                <Input
                  id="maxlen"
                  type="number"
                  min={50}
                  max={2000}
                  inputMode="numeric"
                  aria-invalid={!!e.maxLength}
                  {...register('maxLength', { valueAsNumber: true })}
                />
                {e.maxLength && <p className="text-xs text-destructive">{e.maxLength.message}</p>}
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Private chats</CardTitle>
              <CardDescription>What members can send each other in private chats. The chat with your team always allows pictures and voice messages.</CardDescription>
            </CardHeader>
            <CardContent className="grid gap-3">
              <Controller control={control} name="pmPictures" render={({ field }) => (
                <label className="flex items-start gap-3 rounded-lg border p-3 text-sm">
                  <Switch checked={field.value} onCheckedChange={field.onChange} className="mt-0.5" />
                  <span className="leading-tight"><b className="font-medium"><ImageIcon className="mr-1 inline size-3.5" />Pictures</b>
                    <span className="mt-0.5 block text-xs text-muted-foreground">{field.value ? 'Members can send pictures to each other.' : 'Off: the picture button is hidden in private chats.'}</span></span>
                </label>
              )} />
              <Controller control={control} name="pmVoice" render={({ field }) => (
                <label className="flex items-start gap-3 rounded-lg border p-3 text-sm">
                  <Switch checked={field.value} onCheckedChange={field.onChange} className="mt-0.5" />
                  <span className="leading-tight"><b className="font-medium"><Mic className="mr-1 inline size-3.5" />Voice messages</b>
                    <span className="mt-0.5 block text-xs text-muted-foreground">{field.value ? 'Members can send voice messages to each other.' : 'Off: the microphone is hidden in private chats.'}</span></span>
                </label>
              )} />
              <Controller control={control} name="pmForward" render={({ field }) => (
                <label className="flex items-start gap-3 rounded-lg border p-3 text-sm">
                  <Switch checked={field.value} onCheckedChange={field.onChange} className="mt-0.5" />
                  <span className="leading-tight"><b className="font-medium"><Forward className="mr-1 inline size-3.5" />Forwarding</b>
                    <span className="mt-0.5 block text-xs text-muted-foreground">{field.value ? 'Messages of private chats can be forwarded to other chats.' : 'Off: messages of private chats can’t be forwarded.'}</span></span>
                </label>
              )} />
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Voice messages & media storage</CardTitle>
              <CardDescription>Pictures and voice messages are stored in your file storage (Cloudflare R2). Old ones can be deleted automatically; the messages stay, marked “expired”.</CardDescription>
            </CardHeader>
            <CardContent className="grid gap-4">
              <div className="grid gap-2">
                <Label htmlFor="voicemax"><Mic className="inline size-3.5" /> Longest voice message (seconds)</Label>
                <Input id="voicemax" type="number" min={10} max={600} inputMode="numeric" aria-invalid={!!e.voiceMaxSeconds} {...register('voiceMaxSeconds', { valueAsNumber: true })} />
                {e.voiceMaxSeconds ? <p className="text-xs text-destructive">{e.voiceMaxSeconds.message}</p> : <p className="text-xs text-muted-foreground">Recording stops and sends by itself at this length.</p>}
              </div>
              <div className="grid gap-2">
                <Label htmlFor="retention"><Eraser className="inline size-3.5" /> Delete pictures and voice messages after (days)</Label>
                <Input id="retention" type="number" min={0} max={3650} inputMode="numeric" aria-invalid={!!e.mediaRetentionDays} {...register('mediaRetentionDays', { valueAsNumber: true })} />
                {e.mediaRetentionDays ? <p className="text-xs text-destructive">{e.mediaRetentionDays.message}</p> : (
                  <p className="text-xs text-muted-foreground">{!days ? '0 keeps everything forever.' : `Files older than ${days} day${days === 1 ? '' : 's'} are deleted (checked every 6 hours). Profile photos, logos and partner pictures are never touched.`}</p>
                )}
              </div>
              {usage && (
                <div className="grid gap-1.5 rounded-lg border bg-muted/40 p-3 text-sm">
                  <span className="flex items-center gap-2"><ImageIcon className="size-4 text-muted-foreground" />{usage.pictures.count} picture{usage.pictures.count === 1 ? '' : 's'} · {mb(usage.pictures.bytes)}{usage.pictures.oldest ? ` · oldest ${formatDistanceToNowStrict(new Date(usage.pictures.oldest), { addSuffix: true })}` : ''}</span>
                  <span className="flex items-center gap-2"><Mic className="size-4 text-muted-foreground" />{usage.voices.count} voice message{usage.voices.count === 1 ? '' : 's'} · {mb(usage.voices.bytes)}{usage.voices.oldest ? ` · oldest ${formatDistanceToNowStrict(new Date(usage.voices.oldest), { addSuffix: true })}` : ''}</span>
                </div>
              )}
              <Button type="button" variant="outline" className="w-fit" disabled={cleaning || formState.isDirty || !initial.mediaRetentionDays}
                title={formState.isDirty ? 'Save your changes first' : !initial.mediaRetentionDays ? 'Set a number of days and save first' : undefined}
                onClick={() => startClean(async () => { const r = await runMediaCleanupNow(); if (r.ok && r.data) { toast.success(r.data.pictures + r.data.voices ? `Deleted ${r.data.pictures} picture(s) and ${r.data.voices} voice message(s) · ${mb(r.data.freedBytes)} freed` : 'Nothing old enough to delete'); router.refresh() } else if (!r.ok) toast.error(r.error) })}>
                {cleaning ? <Loader2 className="animate-spin" /> : <Eraser />}Run clean-up now
              </Button>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Banned words</CardTitle>
              <CardDescription>
                One per line. Messages and usernames containing them are refused, also when written
                with tricks like 1d10t or $h1t.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid gap-2">
              <Textarea
                rows={8}
                className="font-mono text-sm"
                aria-label="Banned words, one per line"
                {...register('bannedWords')}
              />
              <p className="text-xs text-muted-foreground">
                {wordCount} word{wordCount === 1 ? '' : 's'}
              </p>
            </CardContent>
          </Card>
        </div>
      </div>
    </form>
  )
}
