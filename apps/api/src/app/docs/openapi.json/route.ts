import { openapi } from '@/api-docs/openapi'
import { checkDocs, docsEnabled, docsServer } from '@/api-docs/enabled'

export const dynamic = 'force-dynamic'

/** GET /docs/openapi.json — the API described in OpenAPI 3.1 (Swagger, Postman, client generators). */
export async function GET(req: Request) {
  if (!docsEnabled()) return new Response('Not found', { status: 404 })
  checkDocs()
  return Response.json(openapi(docsServer(req)), { headers: { 'cache-control': 'no-store', 'access-control-allow-origin': '*' } })
}
