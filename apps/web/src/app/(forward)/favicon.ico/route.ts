import { forward } from '@/web/forward'

/** /favicon.ico → the API server, which draws it from the logo in the back office */
export const dynamic = 'force-dynamic'
export const GET = forward
