/*
 * Sign-in for the reviewers of Google Play and the App Store. They must be able to sign in at any hour and cannot read a
 * code sent by email, so the addresses in REVIEW_EMAILS sign in with the fixed REVIEW_CODE (docs/STORE-FORMS.md §2).
 *
 * Off unless both are set, and off again as soon as one is emptied. It lives in the server's settings and not in the
 * back office, so that nobody on the team can point it at a member's address. It is only for ordinary members: an
 * account that was given a role signs in like everyone else. The addresses need not exist: nothing is ever sent to them.
 */
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
const MOST = 4

/** 000000, 123456, 654321…: the first codes anyone would try */
const easy = (c: string) => /^(\d)\1+$/.test(c) || '01234567890'.includes(c) || '09876543210'.includes(c)

function settings(): { emails: string[]; code: string; problem: string | null } {
  const emails = (process.env.REVIEW_EMAILS || '').split(',').map((e) => e.trim().toLowerCase()).filter(Boolean)
  const code = (process.env.REVIEW_CODE || '').trim()
  const problem =
    !emails.length && !code ? null
    : !emails.length ? 'REVIEW_EMAILS is empty'
    : !code ? 'REVIEW_CODE is empty'
    : !/^\d{6}$/.test(code) ? 'REVIEW_CODE must be 6 digits'
    : easy(code) ? 'REVIEW_CODE is too easy to guess'
    : emails.length > MOST ? `REVIEW_EMAILS has more than ${MOST} addresses`
    : !emails.every((e) => EMAIL.test(e)) ? 'REVIEW_EMAILS has something that is not an email address'
    : null
  return { emails, code, problem }
}

/** Is this one of the reviewers' addresses (and the review sign-in on)? */
export function isReviewEmail(email: string) {
  const s = settings()
  return !s.problem && s.emails.includes(email.trim().toLowerCase())
}

/** The code that always works for this address, or null. `member`: its account, when there is one. */
export function reviewCode(email: string, member: { memberRole?: unknown } | null | undefined): string | null {
  return isReviewEmail(email) && !member?.memberRole ? settings().code : null
}

/** Said in the log at start, so that it isn't forgotten (never the code). */
export function reviewNote(): string | null {
  const s = settings()
  if (s.problem) return `[review] the store reviewers' sign-in is OFF: ${s.problem}`
  return s.emails.length ? `[review] the store reviewers' sign-in is ON for ${s.emails.join(', ')}` : null
}
