import type { GlobalConfig } from 'payload'
import { roles } from '../access'

/*
 * Where uploaded files are stored (src/storage/locations.ts, docs/STORAGE.md). Edited in the back office → Settings → Storage
 * (owners only). Secret keys are stored locked with CHAT_MASTER_KEY and never sent to the browser.
 */
export const StorageSettings: GlobalConfig = {
  slug: 'storage-settings',
  label: 'Storage',
  admin: { group: 'Settings' },
  access: { read: roles('owner'), update: roles('owner') },
  fields: [
    { name: 'active', type: 'text', admin: { description: 'Where new uploads go: local · env · an id below (empty = R2 from the server settings if set, else this server)' } },
    {
      name: 'locations',
      type: 'array',
      fields: [
        { name: 'lid', type: 'text', required: true },
        { name: 'name', type: 'text', required: true },
        { name: 'provider', type: 'select', required: true, options: ['b2', 'r2', 'wasabi', 'aws', 'spaces', 'other'] },
        { name: 'endpoint', type: 'text', required: true },
        { name: 'region', type: 'text' },
        { name: 'bucket', type: 'text', required: true },
        { name: 'accessKeyId', type: 'text', required: true },
        { name: 'secret', type: 'text', admin: { hidden: true }, access: { read: () => false } },
        { name: 'publicUrl', type: 'text' },
        { name: 'pathStyle', type: 'checkbox' },
      ],
    },
  ],
}
