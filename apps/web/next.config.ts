import type { NextConfig } from 'next'
import path from 'path'
import { fileURLToPath } from 'url'

const dirname = path.dirname(fileURLToPath(import.meta.url))

/*
 * The website. It has no database: pages are drawn from the API's answers (src/web/api.ts, API_URL), and the browser's
 * calls to /api, /chat-api, /match-api and /brand are forwarded to the API by src/app/(forward)/* — so the browser only ever
 * talks to this address (no CORS, the sign-in cookie stays on the site's domain).
 */
const nextConfig: NextConfig = {
  images: { localPatterns: [{ pathname: '/api/media/file/**' }] },
  // the monorepo's root: the shared package (packages/shared) lives outside this app's folder
  turbopack: { root: path.resolve(dirname, '../..') },
  outputFileTracingRoot: path.resolve(dirname, '../..'),
  transpilePackages: ['@oddsclub/shared'],
}

export default nextConfig
