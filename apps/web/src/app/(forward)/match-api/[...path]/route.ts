import { forward } from '@/web/forward'

/** /match-api/* → the API server (src/web/forward.ts) */
export const dynamic = 'force-dynamic'
export const GET = forward, POST = forward, PUT = forward, PATCH = forward, DELETE = forward, HEAD = forward, OPTIONS = forward
