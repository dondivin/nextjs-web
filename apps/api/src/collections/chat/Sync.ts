import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'

/*
 * Step 2 of docs/chat-rebuilding.md §31.12: the server side of local-first sync (src/chat/sync.ts).
 * Written only by the server (overrideAccess); the team can look at them, nobody edits them by hand.
 */
const serverOnly = {
  read: ({ req }: { req: { user?: unknown } }) => hasRole(req.user as never, 'owner'),
  create: () => false, update: () => false, delete: () => false,
}

/** One counter per name (the global change sequence): increased atomically, so numbers are never repeated. */
export const SyncCounters: CollectionConfig = {
  slug: 'sync-counters',
  admin: { group: 'System', hidden: true },
  access: serverOnly,
  fields: [
    { name: 'key', type: 'text', required: true, unique: true, index: true },
    { name: 'value', type: 'number', defaultValue: 0 },
  ],
}

/** The change log: "this changed in this stream at number seq". Kept 14 days (TTL index on `at`, made at start). */
export const SyncChanges: CollectionConfig = {
  slug: 'sync-changes',
  admin: { group: 'System', hidden: true },
  access: serverOnly,
  fields: [
    { name: 'seq', type: 'number', required: true, unique: true, index: true },
    { name: 'stream', type: 'text', required: true, index: true },   // a stored room id, 'u:<uid>', 'board'
    { name: 'kind', type: 'text', required: true },                  // msg · me · rel · groups · board
    { name: 'entity', type: 'text' },                                // the message id, the other member's id…
    { name: 'at', type: 'date' },   // (its index is the expiry one, made by syncIndexes)
  ],
}

/** Operations already run, by (account, opId): a retried request returns the first result instead of running twice.
 *  Kept 7 days (TTL index on `at`). */
export const SyncOps: CollectionConfig = {
  slug: 'sync-ops',
  admin: { group: 'System', hidden: true },
  access: serverOnly,
  fields: [
    { name: 'key', type: 'text', required: true, unique: true, index: true },   // '<uid>|<opId>'
    { name: 'action', type: 'text', required: true },
    { name: 'status', type: 'text', required: true },   // running · done
    { name: 'result', type: 'json' },
    { name: 'at', type: 'date' },   // (its index is the expiry one, made by syncIndexes)
  ],
}
