import { docsEnabled } from '@/api-docs/enabled'

export const dynamic = 'force-dynamic'

/*
 * GET /docs — Swagger UI: every API call, with examples, to try from the browser (for the mobile developers).
 * Swagger UI is loaded from unpkg at a fixed version with integrity hashes (the browser refuses any other file), so there
 * is no package to install. Turn the page off with API_DOCS=off.
 */
const V = '5.17.14'
const CSS = { href: `https://unpkg.com/swagger-ui-dist@${V}/swagger-ui.css`, sri: 'sha384-wxLW6kwyHktdDGr6Pv1zgm/VGJh99lfUbzSn6HNHBENZlCN7W602k9VkGdxuFvPn' }
const JS = { src: `https://unpkg.com/swagger-ui-dist@${V}/swagger-ui-bundle.js`, sri: 'sha384-wmyclcVGX/WhUkdkATwhaK1X1JtiNrr2EoYJ+diV3vj4v6OC5yCeSu+yW13SYJep' }

const page = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>OddsClub API</title>
<link rel="stylesheet" href="${CSS.href}" integrity="${CSS.sri}" crossorigin="anonymous">
<style>body{margin:0;background:#fafafa}.topbar{display:none}</style>
</head>
<body>
<div id="ui"></div>
<script src="${JS.src}" integrity="${JS.sri}" crossorigin="anonymous"></script>
<script>
  window.ui = SwaggerUIBundle({
    url: '/docs/openapi.json',
    dom_id: '#ui',
    deepLinking: true,
    persistAuthorization: true,     // the pasted token survives a reload
    tryItOutEnabled: true,
    displayRequestDuration: true,
    filter: true,
    docExpansion: 'none',
    tagsSorter: undefined,
    operationsSorter: undefined,
    // try-it calls never send the browser's site cookie: only the token from Authorize counts, like the app
    requestInterceptor: (r) => { r.credentials = 'omit'; return r },
  })
</script>
</body>
</html>`

export async function GET() {
  if (!docsEnabled()) return new Response('Not found', { status: 404 })
  return new Response(page, { headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-robots-tag': 'noindex' } })
}
