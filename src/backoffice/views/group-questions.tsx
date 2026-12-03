'use client'
import { ArrowUp, ListChecks, Plus, Trash2, Type, X } from 'lucide-react'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Switch } from '@/backoffice/components/ui/switch'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { ANSWER_MAX, OPT_LEN, OPT_MAX, Q_MAX, Q_TEXT_MAX, type Question } from '@/chat/questions'

/** A question as edited here (a new one has no id yet: the server gives it one). */
export type QuestionDraft = Omit<Question, 'id'> & { id?: string }

export const BADGE = {
  none: { label: 'No badge', hint: 'Only the room’s admins see the answer' },
  admins: { label: 'Badge for admins', hint: 'Shown next to the name, to admins only' },
  everyone: { label: 'Badge for everyone', hint: 'Shown next to the name to everyone in the room' },
} as const

/**
 * The room's questions, asked when someone joins (src/chat/questions.ts): a choice or a short text, required or not,
 * and whether the answer shows as a badge. Same rules as the chat's room settings.
 */
export function QuestionsEditor({ value, onChange }: { value: QuestionDraft[]; onChange: (v: QuestionDraft[]) => void }) {
  const set = (i: number, patch: Partial<QuestionDraft>) => onChange(value.map((q, j) => (j === i ? { ...q, ...patch } : q)))
  const move = (i: number, d: -1 | 1) => { const n = [...value]; const [q] = n.splice(i, 1); n.splice(i + d, 0, q); onChange(n) }
  return (
    <div className="grid gap-3">
      {value.length === 0 && <p className="rounded-lg border border-dashed p-4 text-center text-sm text-muted-foreground">No questions: people join without answering anything.</p>}
      {value.map((q, i) => (
        <div key={q.id || 'new' + i} className="grid gap-3 rounded-lg border p-3">
          <div className="flex items-center gap-2">
            <span className="grid size-6 shrink-0 place-items-center rounded-full bg-primary text-xs font-semibold text-primary-foreground">{i + 1}</span>
            <Input value={q.text} maxLength={Q_TEXT_MAX} placeholder="e.g. Your favourite team?" aria-label={`Question ${i + 1}`} onChange={(e) => set(i, { text: e.target.value })} />
            <div className="flex shrink-0">
              <Button type="button" variant="ghost" size="icon" disabled={i === 0} aria-label="Move up" onClick={() => move(i, -1)}><ArrowUp /></Button>
              <Button type="button" variant="ghost" size="icon" className="text-destructive hover:text-destructive" aria-label="Remove question" onClick={() => onChange(value.filter((_, j) => j !== i))}><Trash2 /></Button>
            </div>
          </div>
          <div className="flex flex-wrap gap-2" role="radiogroup" aria-label="Kind of answer">
            {([['choice', 'Choice', ListChecks], ['text', 'Short text', Type]] as const).map(([k, label, Icon]) => (
              <button key={k} type="button" role="radio" aria-checked={q.kind === k}
                onClick={() => set(i, k === 'choice' ? { kind: k, options: q.options.length >= 2 ? q.options : ['', ''] } : { kind: k })}
                className={'flex items-center gap-1.5 rounded-md border px-3 py-1.5 text-sm transition-colors ' + (q.kind === k ? 'border-primary bg-primary/10 font-medium' : 'hover:bg-muted')}>
                <Icon className="size-4" />{label}
              </button>
            ))}
          </div>
          {q.kind === 'choice' ? (
            <div className="grid gap-2">
              {q.options.map((o, j) => (
                <div key={j} className="flex items-center gap-2">
                  <Input value={o} maxLength={OPT_LEN} placeholder={`Choice ${j + 1}`} aria-label={`Choice ${j + 1}`} onChange={(e) => set(i, { options: q.options.map((x, k) => (k === j ? e.target.value : x)) })} />
                  {q.options.length > 2 && <Button type="button" variant="ghost" size="icon" aria-label="Remove choice" onClick={() => set(i, { options: q.options.filter((_, k) => k !== j) })}><X /></Button>}
                </div>
              ))}
              {q.options.length < OPT_MAX && <Button type="button" variant="outline" size="sm" className="w-fit" onClick={() => set(i, { options: [...q.options, ''] })}><Plus />Add a choice</Button>}
            </div>
          ) : <p className="text-xs text-muted-foreground">They type a short answer (up to {ANSWER_MAX} characters, banned words refused).</p>}
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="flex items-center gap-2 text-sm"><Switch checked={q.required} onCheckedChange={(v) => set(i, { required: v })} />Required to join and post</label>
            <div className="grid min-w-0 gap-1">
              <Select value={q.badge} onValueChange={(v) => set(i, { badge: v as Question['badge'] })}>
                <SelectTrigger size="sm" className="w-full" aria-label="Badge"><SelectValue /></SelectTrigger>
                <SelectContent>{Object.entries(BADGE).map(([k, b]) => <SelectItem key={k} value={k}>{b.label}</SelectItem>)}</SelectContent>
              </Select>
              <p className="text-xs text-muted-foreground">{BADGE[q.badge].hint}</p>
            </div>
          </div>
        </div>
      ))}
      {value.length < Q_MAX && (
        <Button type="button" variant="outline" className="w-fit" onClick={() => onChange([...value, { text: '', kind: 'choice', options: ['', ''], required: true, badge: 'none' }])}><Plus />Add a question</Button>
      )}
      <p className="text-xs text-muted-foreground">Asked when someone joins (also with “Ask to join”: you see the answers with the request). Members who came in another way (invite link, “Add all members”, or before a question was added) read the room but answer the required questions before they can post. Owner, co-admins and the team never have to.</p>
    </div>
  )
}
