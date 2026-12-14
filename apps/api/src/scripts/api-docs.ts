/*
 * The API foundation's files, made from the code and the API description (src/api-docs/):
 *
 *   pnpm api:docs     write them all:
 *                       apps/api/src/api-docs/errors.gen.ts            errors of every action, read from src/chat/service.ts
 *                       docs/api/openapi.json                          the API description (the reference copy CI compares to)
 *                       docs/api/oddsclub.postman_collection.json      for Postman / Bruno / Insomnia
 *                       apps/mobile/lib/services/api/generated/*.dart  the mobile app's client (when apps/mobile exists)
 *   pnpm api:check    write nothing; fail when one of them is out of date, when a server action is not described,
 *                     or when the description changed in a way that breaks apps already installed (compared with
 *                     docs/api/openapi.json on the base branch: --base <git ref or file>, default origin/main).
 *
 * Plain file work: no database, no server, no network.
 */
import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { openapi, undocumented } from '../api-docs/openapi'
import { actionErrors, errorsModule } from '../api-docs/gen/errors'
import { postmanCollection } from '../api-docs/gen/postman'
import { dartClient } from '../api-docs/gen/dart'
import { breakingChanges } from '../api-docs/gen/breaking'
import { en } from '../i18n/strings'

const API = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const ROOT = resolve(API, '../..')
const SNAPSHOT = 'docs/api/openapi.json'
const DART_DIR = 'apps/mobile/lib/services/api/generated'
const SNAPSHOT_SERVER = 'http://localhost:3001'

const read = (p: string) => readFileSync(join(ROOT, p), 'utf8')
const args = process.argv.slice(2)
const mode = args[0] === 'check' ? 'check' : 'write'
const argOf = (name: string) => { const i = args.indexOf('--' + name); return i >= 0 ? args[i + 1] : undefined }

// 1. everything, made in memory
const errors = actionErrors(read('apps/api/src/chat/service.ts'), read('apps/api/src/chat/actions.ts'), en)
const spec = openapi(SNAPSHOT_SERVER, errors)
const files: Record<string, string> = {
  'apps/api/src/api-docs/errors.gen.ts': errorsModule(errors),
  [SNAPSHOT]: JSON.stringify(spec, null, 2) + '\n',
  'docs/api/oddsclub.postman_collection.json': JSON.stringify(postmanCollection(spec as never), null, 2) + '\n',
}
const hasApp = existsSync(join(ROOT, 'apps/mobile/pubspec.yaml'))
if (hasApp) for (const [name, code] of Object.entries(dartClient(spec as never))) files[`${DART_DIR}/${name}`] = code

// 2. every server action described?
const actionsSrc = read('apps/api/src/chat/actions.ts')
const serverActions = [...actionsSrc.matchAll(/(?:'([\w-]+)'|\b([a-z]\w*)):\s*chat\.[a-z]\w*/g)].map((m) => m[1] || m[2])
const special = (actionsSrc.match(/SPECIAL_ACTIONS = \[([^\]]*)\]/)?.[1] || '').match(/'([\w-]+)'/g)?.map((s) => s.slice(1, -1)) || []
const missing = undocumented([...serverActions, ...special])

if (mode === 'write') {
  for (const [p, content] of Object.entries(files)) {
    const full = join(ROOT, p)
    mkdirSync(dirname(full), { recursive: true })
    const before = existsSync(full) ? readFileSync(full, 'utf8') : null
    if (before !== content) { writeFileSync(full, content); console.log('wrote ' + p) } else console.log('same  ' + p)
  }
  if (!hasApp) console.log('(no apps/mobile yet: the Dart client is written once it exists)')
  if (missing.length) { console.error('\nNot described in src/api-docs/openapi.ts: ' + missing.join(', ')); process.exit(1) }
  process.exit(0)
}

// ---- check
let stale = false, breakingFound = false
const fail = (m: string) => { stale = true; console.error('✗ ' + m) }
if (missing.length) fail('server actions not described in src/api-docs/openapi.ts: ' + missing.join(', '))
for (const [p, content] of Object.entries(files)) {
  const full = join(ROOT, p)
  if (!existsSync(full)) fail(`${p} is missing: run pnpm api:docs`)
  else if (readFileSync(full, 'utf8') !== content) fail(`${p} is out of date: run pnpm api:docs and commit the result`)
}
if (!stale) console.log(`✓ ${Object.keys(files).length} generated files are current, every action is described`)

const baseRef = argOf('base') || 'origin/main'
let base: string | null = null
if (existsSync(baseRef)) base = readFileSync(baseRef, 'utf8')
else {
  try { base = execFileSync('git', ['show', `${baseRef}:${SNAPSHOT}`], { cwd: ROOT, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }) } catch { base = null }
}
if (!base) console.log(`- no ${SNAPSHOT} on ${baseRef} yet: nothing to compare with (the first one becomes the reference)`)
else {
  const changes = breakingChanges(JSON.parse(base), spec as never)
  for (const c of changes.filter((x) => !x.breaking)) console.log(`  · ${c.where}: ${c.what}`)
  const breaking = changes.filter((c) => c.breaking)
  for (const c of breaking) console.error(`✗ BREAKING ${c.where}: ${c.what}`)
  if (breaking.length) {
    breakingFound = true
    console.error('\nApps already installed would break. Keep the old shape (add a new field or call instead); if every app in use is already updated, run with --allow-breaking.')
  } else console.log(`✓ no breaking change compared with ${baseRef} (${changes.length} safe change${changes.length === 1 ? '' : 's'})`)
}
process.exit(stale || (breakingFound && !args.includes('--allow-breaking')) ? 1 : 0)
