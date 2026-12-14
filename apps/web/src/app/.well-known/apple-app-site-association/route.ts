/**
 * iOS Universal Links: lets the OddsClub app open https://<site>/signin links itself (the sign-in email's link).
 * APPLE_APP_ID: "<Team ID>.<bundle id>", e.g. ABCDE12345.com.oddsclub.oddsclub (comma-separated for several).
 * The app declares the domain under Associated Domains: applinks:<site domain>.
 */
export const dynamic = 'force-dynamic'

export function GET() {
  const appIDs = (process.env.APPLE_APP_ID || '').split(',').map((s) => s.trim()).filter((s) => /^[A-Z0-9]{10}\.[\w.-]+$/.test(s))
  return Response.json(
    { applinks: { details: appIDs.length ? [{ appIDs, components: [{ '/': '/signin', comment: 'sign-in link from the email' }] }] : [] } },
    { headers: { 'cache-control': 'public, max-age=3600' } },
  )
}
