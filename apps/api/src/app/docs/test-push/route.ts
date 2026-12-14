import { testNotes, testPushOn } from '@/chat/push-native'
import { docsEnabled } from '@/api-docs/enabled'

export const dynamic = 'force-dynamic'

/**
 * GET /docs/test-push?token=test-my-phone — the notifications the server "sent" to a test device (development only:
 * PUSH_TEST=on, NODE_ENV ≠ production). Lets the mobile developer check the notification flow without Firebase or Apple.
 */
export async function GET(req: Request) {
  if (!docsEnabled() || !testPushOn()) return new Response('Not found', { status: 404 })
  const token = new URL(req.url).searchParams.get('token') || ''
  const notes = testNotes(token).map(({ at, token: t, title, body, tag, data }) => ({ at, token: t, title, body, tag, data }))
  return Response.json({ notes }, { headers: { 'cache-control': 'no-store', 'access-control-allow-origin': '*' } })
}
