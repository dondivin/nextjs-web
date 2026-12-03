/*
 * Group questions (asked when joining) and the badges their answers can become.
 *
 * A room (chat-rooms.questions, JSON) has up to Q_MAX questions:
 *   { id, text, kind: 'choice' | 'text', options: string[] (choice), required, badge: 'none' | 'admins' | 'everyone' }
 * A member's answers live on their membership (chat-room-members.answers, JSON): { [questionId]: answer }.
 * Leaving the room deletes the membership, so the answers go with it.
 *
 * badge: none     → the answer is only seen by the room's admins (owner, co-admins, the team)
 *        admins   → also shown as a badge next to the member's name, to admins only
 *        everyone → shown as a badge to everyone who can read the room
 * A member who hasn't answered the required questions reads the room but can't post until they do (people who came in
 * through an invite link, auto-add, or before the questions were added). Owner, admins and the team never have to.
 *
 * Shared by the chat (src/chat/service.ts, groups.ts) and the back office (actions/groups.ts).
 */
export type Question = { id: string; text: string; kind: 'choice' | 'text'; options: string[]; required: boolean; badge: 'none' | 'admins' | 'everyone' }
export type Answers = Record<string, string>

export const Q_MAX = 8            // questions per room
export const Q_TEXT_MAX = 120     // a question
export const OPT_MAX = 12         // choices per question
export const OPT_LEN = 40         // a choice
export const ANSWER_MAX = 30      // a free-text answer (short: it can be a badge)

/** Why questions or answers were refused (the chat turns the code into a translated message, the back office into English). */
export class QuestionError extends Error {
  constructor(public code: 'max' | 'text' | 'options' | 'required' | 'choice' | 'long' | 'words', public n?: number) { super(code) }
}

const BADGES = ['none', 'admins', 'everyone'] as const
const clean = (v: unknown, max: number) => String(v ?? '').replace(/\s+/g, ' ').trim().slice(0, max)
const newId = () => Math.random().toString(36).slice(2, 10)

/** The room's questions as stored (anything malformed is dropped). */
export function questionsOf(room: { questions?: unknown } | null | undefined): Question[] {
  const raw = room && Array.isArray(room.questions) ? room.questions : []
  return raw.filter((q): q is Question => !!q && typeof q === 'object' && typeof q.id === 'string' && typeof q.text === 'string')
    .map((q) => ({ id: q.id, text: q.text, kind: q.kind === 'text' ? 'text' : 'choice', options: Array.isArray(q.options) ? q.options.map(String) : [], required: !!q.required, badge: BADGES.includes(q.badge) ? q.badge : 'none' }))
}

/**
 * Questions sent by an editor (chat room settings or back office), checked and tidied. Keeps the ids of existing
 * questions (so answers stay attached), gives new ones an id. `check` refuses banned words (returns a message or null).
 */
export function cleanQuestions(raw: unknown, check?: (text: string) => string | null): Question[] {
  if (!Array.isArray(raw)) return []
  if (raw.length > Q_MAX) throw new QuestionError('max', Q_MAX)
  const seen = new Set<string>()
  return raw.map((r, i) => {
    const q = (r && typeof r === 'object' ? r : {}) as Record<string, unknown>
    const text = clean(q.text, Q_TEXT_MAX)
    if (text.length < 2) throw new QuestionError('text', i + 1)
    const kind = q.kind === 'text' ? 'text' : 'choice'
    const options = kind === 'choice' ? (Array.isArray(q.options) ? q.options : []).map((o) => clean(o, OPT_LEN)).filter(Boolean) : []
    if (kind === 'choice' && (options.length < 2 || options.length > OPT_MAX || new Set(options.map((o) => o.toLowerCase())).size !== options.length)) throw new QuestionError('options', i + 1)
    if (check) for (const t of [text, ...options]) if (check(t)) throw new QuestionError('words', i + 1)
    let id = typeof q.id === 'string' && /^[a-z0-9]{4,12}$/.test(q.id) ? q.id : newId()
    while (seen.has(id)) id = newId()
    seen.add(id)
    return { id, text, kind, options, required: q.required === true || q.required === 'true', badge: BADGES.includes(q.badge as never) ? (q.badge as Question['badge']) : 'none' }
  })
}

/** A member's answers, checked against the questions: required ones present, a choice among the options, text short. */
export function cleanAnswers(qs: Question[], raw: unknown, check?: (text: string) => string | null): Answers {
  const src = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>
  const out: Answers = {}
  for (const q of qs) {
    const a = clean(src[q.id], q.kind === 'text' ? ANSWER_MAX + 1 : OPT_LEN)
    if (!a) { if (q.required) throw new QuestionError('required'); continue }
    if (q.kind === 'choice' && !q.options.includes(a)) throw new QuestionError('choice')
    if (q.kind === 'text' && a.length > ANSWER_MAX) throw new QuestionError('long', ANSWER_MAX)
    if (q.kind === 'text' && check && check(a)) throw new QuestionError('words')
    out[q.id] = a
  }
  return out
}

/** Stored answers (anything that isn't text is dropped). */
export function answersOf(row: { answers?: unknown } | null | undefined): Answers {
  const a = row && row.answers && typeof row.answers === 'object' && !Array.isArray(row.answers) ? (row.answers as Record<string, unknown>) : {}
  const out: Answers = {}
  for (const k of Object.keys(a)) if (typeof a[k] === 'string' && a[k]) out[k] = a[k] as string
  return out
}

/** Every required question answered (still a valid choice: options can change after someone answered). */
export function hasAnswered(qs: Question[], a: Answers) {
  return qs.every((q) => !q.required || (!!a[q.id] && (q.kind === 'text' || q.options.includes(a[q.id]))))
}

/** The badges a viewer sees for one member: answers of badge questions, 'admins' ones only for the room's admins. */
export function badgesFor(qs: Question[], a: Answers, viewerIsAdmin: boolean): string[] {
  return qs.filter((q) => (q.badge === 'everyone' || (q.badge === 'admins' && viewerIsAdmin)) && a[q.id] && (q.kind === 'text' || q.options.includes(a[q.id]))).map((q) => a[q.id])
}
