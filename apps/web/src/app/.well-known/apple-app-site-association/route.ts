/**
 * iOS Universal Links: lets the TalkBie app open https://<site>/signin (the sign-in email's link) and
 * https://<site>/<lang>/chat/join-<token> (a group's invite link) itself.
 * APPLE_APP_ID: "<Team ID>.<bundle id>", e.g. ABCDE12345.com.talkbie.app (comma-separated for several).
 * The app declares the domain under Associated Domains: applinks:<site domain>.
 */
export const dynamic = 'force-dynamic'

export function GET() {
  const appIDs = (process.env.APPLE_APP_ID || '').split(',').map((s) => s.trim()).filter((s) => /^[A-Z0-9]{10}\.[\w.-]+$/.test(s))
  return Response.json(
    { applinks: { details: appIDs.length ? [{ appIDs, components: [{ '/': '/signin', comment: 'sign-in link from the email' }, { '/': '/*/chat/join-*', comment: 'invite link of a group' }] }] : [] } },
    { headers: { 'cache-control': 'public, max-age=3600' } },
  )
}
