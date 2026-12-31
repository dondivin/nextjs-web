/**
 * Android App Links: lets the TalkBie app open https://<site>/signin and invite links itself (the paths are in its manifest).
 * ANDROID_CERT_SHA256: the SHA-256 fingerprint(s) of the app's signing certificate (Play Console → App integrity → App
 * signing key), comma-separated, "AA:BB:…". ANDROID_PACKAGE: the app id (default com.talkbie.app).
 */
export const dynamic = 'force-dynamic'

export function GET() {
  const fingerprints = (process.env.ANDROID_CERT_SHA256 || '').split(',').map((s) => s.trim().toUpperCase()).filter((s) => /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(s))
  const body = fingerprints.length
    ? [{ relation: ['delegate_permission/common.handle_all_urls'], target: { namespace: 'android_app', package_name: process.env.ANDROID_PACKAGE || 'com.talkbie.app', sha256_cert_fingerprints: fingerprints } }]
    : []
  return Response.json(body, { headers: { 'cache-control': 'public, max-age=3600' } })
}
