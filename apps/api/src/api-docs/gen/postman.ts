/*
 * A Postman collection (v2.1, also opened by Bruno and Insomnia) made from the OpenAPI description.
 * One folder per tag, one request per call, with the example bodies. Variables: baseUrl, token, locale.
 * Signing in (login / signup / reset / refresh) saves the token into {{token}}, so every other call is signed in.
 */
type Op = { tags?: string[]; summary?: string; description?: string; operationId: string; parameters?: { $ref?: string; name?: string; in?: string; required?: boolean; schema?: { example?: unknown; default?: unknown } }[]; requestBody?: { content: Record<string, { schema?: { $ref?: string }; example?: unknown }> }; security?: unknown[] }
type Spec = { info: { title: string; description: string }; paths: Record<string, Record<string, Op>>; components: { schemas: Record<string, { properties?: Record<string, { type?: string; format?: string; description?: string }> }> } }

const SAVES_TOKEN = new Set(['login', 'signup', 'reset', 'refresh', 'teamLogin'])

export function postmanCollection(spec: Spec) {
  const folders = new Map<string, unknown[]>()
  for (const [path, ops] of Object.entries(spec.paths)) {
    for (const [method, op] of Object.entries(ops)) {
      const header: { key: string; value: string }[] = [{ key: 'x-oc-locale', value: '{{locale}}' }]
      const query: { key: string; value: string }[] = []
      for (const p of op.parameters || []) {
        if (p.$ref?.endsWith('/client')) header.push({ key: 'x-oc-client', value: 'app' })
        if (p.in === 'query' && p.name) query.push({ key: p.name, value: String(p.name === 'locale' ? '{{locale}}' : p.schema?.example ?? p.schema?.default ?? '') })
      }
      let body: unknown
      const content = op.requestBody?.content || {}
      if (content['application/json']) {
        header.push({ key: 'content-type', value: 'application/json' })
        body = { mode: 'raw', raw: JSON.stringify(content['application/json'].example ?? {}, null, 2), options: { raw: { language: 'json' } } }
      } else if (content['multipart/form-data']) {
        const name = (content['multipart/form-data'].schema?.$ref || '').split('/').pop() as string
        const props = spec.components.schemas[name]?.properties || {}
        body = { mode: 'formdata', formdata: Object.entries(props).map(([key, f]) => (f.format === 'binary' ? { key, type: 'file', src: [], description: f.description } : { key, type: 'text', value: '', description: f.description })) }
      }
      const isPublic = Array.isArray(op.security) && op.security.length === 1
      const item = {
        name: `${op.summary || op.operationId} (${op.operationId})`,
        request: {
          method: method.toUpperCase(),
          header,
          ...(body ? { body } : {}),
          url: { raw: '{{baseUrl}}' + path + (query.length ? '?' + query.map((q) => `${q.key}=${q.value}`).join('&') : ''), host: ['{{baseUrl}}'], path: path.split('/').filter(Boolean), ...(query.length ? { query } : {}) },
          description: op.description || '',
          ...(isPublic ? { auth: { type: 'noauth' } } : {}),
        },
        ...(SAVES_TOKEN.has(op.operationId) ? { event: [{ listen: 'test', script: { type: 'text/javascript', exec: ["const r = pm.response.json(); if (r.token) pm.collectionVariables.set('token', r.token);"] } }] } : {}),
      }
      const tag = op.tags?.[0] || 'Other'
      folders.set(tag, [...(folders.get(tag) || []), item])
    }
  }
  return {
    info: { name: spec.info.title, description: spec.info.description, schema: 'https://schema.getpostman.com/json/collection/v2.1.0/collection.json' },
    auth: { type: 'bearer', bearer: [{ key: 'token', value: '{{token}}', type: 'string' }] },
    variable: [
      { key: 'baseUrl', value: 'http://localhost:3001', description: 'The API server (production: https://api.<domain>)' },
      { key: 'token', value: '', description: 'Filled in by login / signup / reset / refresh' },
      { key: 'locale', value: 'en' },
    ],
    item: [...folders.entries()].map(([name, item]) => ({ name, item })),
  }
}
