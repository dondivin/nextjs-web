import { testMailOn, testMails } from '@/chat/mail'
import { docsEnabled } from '@/api-docs/enabled'

export const dynamic = 'force-dynamic'

/**
 * GET /docs/test-mail?to=ana@example.test — the emails the server "sent" to that address (development only: MAIL_TEST=on,
 * NODE_ENV ≠ production). Lets the app developer read sign-in codes without an SMTP account.
 */
export async function GET(req: Request) {
  if (!docsEnabled() || !testMailOn()) return new Response('Not found', { status: 404 })
  const to = new URL(req.url).searchParams.get('to') || ''
  return Response.json({ mails: testMails(to) }, { headers: { 'cache-control': 'no-store' } })
}
