import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { StorageView } from '@/backoffice/views/storage-settings'
import { storageSettings } from '@/storage/locations'
import { storageOverview } from '@/storage/move'
import { encryptionOn } from '@/chat/crypto'

export const metadata: Metadata = { title: 'Storage' }
export const dynamic = 'force-dynamic'

export default async function StoragePage() {
  await requireUser('owner')
  const payload = await payloadClient()
  const [o, st] = await Promise.all([storageOverview(payload), storageSettings(payload)])
  return (
    <StorageView
      active={o.active}
      usage={o.usage}
      disk={o.disk}
      move={o.move}
      canStoreKeys={encryptionOn()}
      locations={o.locations.map((l) => ({
        id: l.id, name: l.name, kind: l.kind, builtIn: l.builtIn, missing: !!l.missing, provider: l.provider || null,
        where: l.kind === 'local' ? l.root || '' : [l.bucket, l.endpoint?.replace(/^https?:\/\//, '')].filter(Boolean).join(' · '),
        publicUrl: l.publicUrl || null,
      }))}
      editable={st.locations.map((l) => ({
        lid: l.lid, name: l.name, provider: l.provider, endpoint: l.endpoint, region: l.region || '', bucket: l.bucket,
        accessKeyId: l.accessKeyId, secret: '', publicUrl: l.publicUrl || '', pathStyle: !!l.pathStyle,
      }))}
    />
  )
}
