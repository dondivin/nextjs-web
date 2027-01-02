import { mongooseAdapter } from '@payloadcms/db-mongodb'
import { lexicalEditor } from '@payloadcms/richtext-lexical'
import { routedStorage } from './storage/plugin'
import { stampLocations } from './storage/move'
import path from 'path'
import { buildConfig, type Plugin } from 'payload'
import { fileURLToPath } from 'url'
import sharp from 'sharp'

import { Users } from './collections/Users'
import { Media } from './collections/Media'
import { Languages } from './collections/Languages'
import { Translations } from './collections/Translations'
import { Partners } from './collections/Partners'
import { Matches } from './collections/Matches'
import { SiteSettings } from './globals/SiteSettings'
import { ChatSettings } from './globals/ChatSettings'
import { FootballSettings } from './globals/FootballSettings'
import { Biography } from './globals/Biography'
import { StorageSettings } from './globals/StorageSettings'
import { EmailSettings } from './globals/EmailSettings'
import { holdLock, startCluster } from './chat/cluster'
import { startLinkSafety } from './chat/link-safety'
import { startFootballSync } from './football/sync'
import { Members } from './collections/chat/Members'
import { ChatMessages } from './collections/chat/ChatMessages'
import { ChatReports } from './collections/chat/ChatReports'
import { PasswordResets } from './collections/chat/PasswordResets'
import { ChatImages } from './collections/chat/ChatImages'
import { ChatRequests } from './collections/chat/ChatRequests'
import { ChatRooms } from './collections/chat/ChatRooms'
import { ChatRoomMembers } from './collections/chat/ChatRoomMembers'
import { MemberRoles } from './collections/chat/MemberRoles'
import { ChatReceipts } from './collections/chat/ChatReceipts'
import { ChatVoice } from './collections/chat/ChatVoice'
import { ChatAttachments } from './collections/chat/ChatAttachments'
import { ChatMessageEdits, ChatTranslations, LinkPreviews, TranslateUsage } from './collections/chat/ChatExtras'
import { Stickers } from './collections/Stickers'
import { Wallpapers } from './collections/Wallpapers'
import { ChatKeys } from './collections/chat/ChatKeys'
import { PushSubscriptions } from './collections/chat/PushSubscriptions'
import { Predictions } from './collections/chat/Predictions'
import { SyncChanges, SyncCounters, SyncOps } from './collections/chat/Sync'
import { syncIndexes } from './chat/sync'
import { authIndexes } from './chat/auth'
import { e2eeIndexes } from './chat/e2ee'
import { MemberStickers } from './collections/chat/MemberStickers'
import { AuthChallenges, MemberDevices } from './collections/chat/Auth'
import { ChatFiles, E2eeIdentities, E2eeInbox, E2eePreKeys } from './collections/chat/E2ee'
import { Stories, StoryFiles, StoryMedia, StoryViews } from './collections/chat/Stories'
import { Calls } from './collections/chat/Calls'
import { GroupCalls } from './collections/chat/GroupCalls'
import { Backups } from './collections/chat/Backups'
import { seed } from './seed/seed'

const filename = fileURLToPath(import.meta.url)
const dirname = path.dirname(filename)

// Uploads (site images, chat pictures, voice messages, personal stickers): stored on this server's disk or on a storage service
// (Backblaze B2, Cloudflare R2, Wasabi…), chosen in the back office → Settings → Storage. R2_* in .env still works as before.
// See src/storage/ and docs/STORAGE.md.
const plugins: Plugin[] = [routedStorage()]

// Addresses that may send the sign-in cookie: this API (its back office, /cms) and the public website, which forwards
// /api, /chat-api… here keeping the browser's Origin (apps/web). Empty (local development) = any.
const trustedOrigins = [process.env.NEXT_PUBLIC_SERVER_URL, process.env.SITE_URL].flatMap((u) => { try { return u ? [new URL(u).origin] : [] } catch { return [] } })

export default buildConfig({
  // empty on purpose: file addresses stay relative (/api/media/file/…), so the website loads them through its own address
  // (with its cookie: private chat pictures) and the back office from this one. The app prefixes the API's address.
  serverURL: '',
  csrf: [...new Set(trustedOrigins)],
  // Payload's built-in admin moved to /cms (raw data editor for the owner). The TalkBie back office lives at /admin.
  routes: { admin: '/cms' },
  admin: {
    user: Users.slug,
    meta: { titleSuffix: ' · TalkBie admin' },
    importMap: {
      baseDir: path.resolve(dirname),
    },
  },
  collections: [Users, Media, Partners, Matches, Languages, Translations, Members, ChatMessages, ChatReports, PasswordResets, ChatImages, ChatRequests, ChatRooms, ChatRoomMembers, MemberRoles, ChatReceipts, ChatVoice, ChatAttachments, ChatMessageEdits, LinkPreviews, ChatTranslations, TranslateUsage, Stickers, MemberStickers, Wallpapers, ChatKeys, PushSubscriptions, Predictions, SyncCounters, SyncChanges, SyncOps,
    AuthChallenges, MemberDevices, E2eeIdentities, E2eePreKeys, E2eeInbox, ChatFiles, Stories, StoryViews, StoryMedia, StoryFiles, Calls, GroupCalls, Backups],
  globals: [SiteSettings, ChatSettings, FootballSettings, Biography, StorageSettings, EmailSettings],
  editor: lexicalEditor(),
  secret: process.env.PAYLOAD_SECRET || '',
  typescript: {
    outputFile: path.resolve(dirname, 'payload-types.ts'),
  },
  db: mongooseAdapter({
    url: process.env.DATABASE_URL || '',
  }),
  sharp,
  plugins,
  // fill an empty database with the prototype content (partners + themes, languages, all texts, matches, chat rules)
  onInit: async (payload) => {
    startCluster()   // several processes (only with REDIS_URL, docs/SCALING.md)
    // football matches from API-Football (only with API_FOOTBALL_KEY set; switched on in the back office)
    startFootballSync(payload)
    startLinkSafety(payload)   // the list of dangerous sites (src/chat/link-safety.ts)
    // local-first sync: the change log's and operations' TTL indexes (src/chat/sync.ts)
    void syncIndexes(payload)
    void authIndexes(payload)   // sign-in challenges go a day after they end
    void e2eeIndexes(payload)   // unclaimed encryption boxes go after 30 days; one pre-key id per member
    // files uploaded before storage locations existed: record where they are (once; cheap when nothing is left)
    if (await holdLock('stamp', 60_000)) await stampLocations(payload).catch((e) => payload.logger.error({ err: e, msg: '[storage] recording file locations failed' }))
    if (process.env.OC_AUTO_SEED === 'false') return
    if (!(await holdLock('seed', 60_000))) return   // another process is doing it
    try {
      await seed(payload)
    } catch (e) {
      payload.logger.error({ err: e, msg: '[seed] failed' })
    }
  },
})
