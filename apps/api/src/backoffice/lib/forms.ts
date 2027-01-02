import { z } from 'zod'

/** Form schemas shared by the back-office forms (client) and their server actions. */

const num = (min?: number, max?: number) => {
  let n = z.number({ error: 'Enter a number' })
  if (min !== undefined) n = n.min(min)
  if (max !== undefined) n = n.max(max)
  return n.nullable()
}

/* ---------- matches ---------- */
export const matchSchema = z
  .object({
    sport: z.enum(['football', 'basketball', 'tennis', 'esports', 'hockey', 'volleyball', 'other']),
    league: z.string().max(80),
    home: z.string().trim().min(1, 'Required').max(60),
    away: z.string().trim().min(1, 'Required').max(60),
    status: z.enum(['upcoming', 'live', 'ft']),
    startsAt: z.string().nullable(), // ISO date or null
    minute: num(0, 200),
    scoreHome: num(0, 999),
    scoreAway: num(0, 999),
    oddsHome: num(1, 1000),
    oddsDraw: num(1, 1000),
    oddsAway: num(1, 1000),
    order: z.number({ error: 'Enter a number' }).int(),
    active: z.boolean(),
  })
export type MatchForm = z.infer<typeof matchSchema>

/* ---------- per-language text ---------- */
export const localized = z.array(z.object({ locale: z.string(), value: z.string().max(2000) }))
export type Localized = z.infer<typeof localized>

/* ---------- site settings ---------- */
export const siteSchema = z.object({
  siteName: z.string().trim().min(1, 'Required').max(60),
  defaultPartner: z.string().nullable(),
  agentName: z.string().trim().max(40),
  helpline: localized,
  companyLine: localized,
  legalName: z.string().trim().max(120),
  legalAddress: z.string().trim().max(200),
  privacyEmail: z.union([z.literal(''), z.email('Enter an e-mail address')]),
  seoDescription: localized,
})
export type SiteForm = z.infer<typeof siteSchema>

/* ---------- chat settings ---------- */
export const chatSchema = z.object({
  slowModeSeconds: z.number({ error: 'Enter a number' }).int().min(0, '0 to 120').max(120, '0 to 120'),
  maxLength: z.number({ error: 'Enter a number' }).int().min(50, '50 to 2000').max(2000, '50 to 2000'),
  voiceMaxSeconds: z.number({ error: 'Enter a number' }).int().min(10, '10 to 600 seconds').max(600, '10 to 600 seconds'),
  mediaRetentionDays: z.number({ error: 'Enter a number' }).int().min(0, '0 to 3650 days').max(3650, '0 to 3650 days'),
  pmPictures: z.boolean(),   // private chats between members: pictures
  pmVoice: z.boolean(),      // … and voice messages
  pmForward: z.boolean(),    // … and forwarding their messages
  bannedWords: z.string().max(20000), // one per line in the form
})
export type ChatForm = z.infer<typeof chatSchema>

/* ---------- terms and agreements (what a new member agrees to when they create an account) ---------- */
export const termsSchema = z.object({
  rules: z.array(z.object({ icon: z.string(), title: localized, body: localized })),
})
export type TermsForm = z.infer<typeof termsSchema>

/* ---------- community lounge (the chat's built-in main room) ---------- */
export const loungeSchema = z.object({
  chatTitle: localized,
  name: localized,
  subtitle: localized,
  description: localized,
  postBy: z.enum(['everyone', 'team']),
  mediaView: z.enum(['everyone', 'members', 'team', 'none']),
  mediaSave: z.boolean(),
})
export type LoungeForm = z.infer<typeof loungeSchema>

/* ---------- team ---------- */
export const ROLE_OPTIONS = [
  { value: 'owner', label: 'Owner', hint: 'Everything, including team accounts' },
  { value: 'editor', label: 'Editor', hint: 'Partners, matches, site settings' },
  { value: 'translator', label: 'Translator', hint: 'Languages and translations' },
  { value: 'moderator', label: 'Moderator', hint: 'Chat moderation, matches, talks to members as the partner team' },
] as const
export const roleEnum = z.enum(['owner', 'editor', 'translator', 'moderator'])
export const newMemberSchema = z.object({
  name: z.string().trim().min(1, 'Required').max(60),
  email: z.string().trim().toLowerCase().email('Enter a valid email address'),
  roles: z.array(roleEnum).min(1, 'Pick at least one role'),
})
export type NewMemberForm = z.infer<typeof newMemberSchema>

/* ---------- own account ---------- */
export const accountSchema = z.object({
  name: z.string().trim().max(60),
  email: z.string().trim().toLowerCase().email('Enter a valid email address'),
  newPassword: z.string().refine((v) => !v || v.length >= 8, 'At least 8 characters'),
  currentPassword: z.string(),
})
export type AccountForm = z.infer<typeof accountSchema>

/* ---------- groups & channels ---------- */
export const groupSchema = z.object({
  name: z.string().trim().min(2, 'At least 2 characters').max(60),
  description: z.string().max(300),
  rules: z.string().max(1000),
  bannedWords: z.string().max(5000),   // the room's own blocked words, one per line / comma-separated (src/chat/words.ts)
  kind: z.enum(['group', 'channel']),
  join: z.enum(['open', 'request', 'invite']),
  visibility: z.enum(['public', 'members', 'hidden']),
  preview: z.boolean(),
  autoAdd: z.boolean(),
  active: z.boolean(),
  order: z.number({ error: 'Enter a number' }).int(),
  mediaView: z.enum(['everyone', 'members', 'team', 'none']),
  mediaSave: z.boolean(),
  allowForward: z.boolean(),   // its messages can be forwarded to other chats
  // a group's own choices (a channel: its admins write and send links, its followers don't see each other)
  membersPost: z.boolean(),
  membersLink: z.boolean(),
  memberContact: z.boolean(),
  // questions asked when joining (checked again on the server: src/chat/questions.ts)
  questions: z.array(z.object({
    id: z.string().optional(),
    text: z.string().trim().min(2, 'Each question needs 2 to 120 characters').max(120),
    kind: z.enum(['choice', 'text']),
    options: z.array(z.string().max(40)),
    required: z.boolean(),
    badge: z.enum(['none', 'admins', 'everyone']),
  })).max(8),
})
export type GroupForm = z.infer<typeof groupSchema>

/* ---------- member roles ---------- */
export const roleSchema = z.object({
  name: z.string().trim().min(2, 'At least 2 characters').max(30),
  description: z.string().max(140),
  color: z.string().regex(/^#[0-9a-fA-F]{6}$/, 'Use a 6-digit hex colour'),
  isDefault: z.boolean(),
  order: z.number({ error: 'Enter a number' }).int(),
  createGroups: z.boolean(),
  createChannels: z.boolean(),
  maxRooms: z.number({ error: 'Enter a number' }).int().min(0).max(100),
  sendPictures: z.boolean(),
  privateChats: z.boolean(),
  showBadge: z.boolean(),
})
export type RoleForm = z.infer<typeof roleSchema>

/* ---------- API-Football (back office → Matches) ---------- */
export const footballSchema = z.object({
  enabled: z.boolean(),
  leagues: z.array(z.object({ leagueId: z.number().int().positive(), name: z.string().min(1).max(120), country: z.string().max(80), logo: z.string().max(300), season: z.number().int().min(1990).max(2100) })).max(40),
  daysAhead: z.number().int().min(0).max(7),
  keepFinishedHours: z.number().int().min(0).max(48),
  bookmakerId: z.number().int().positive().nullable(),
  bookmakerName: z.string().max(80).nullable(),
  matchEvents: z.boolean(),
})
export type FootballForm = z.infer<typeof footballSchema>

/* ---------- Biography page (back office → Biography) ---------- */
const loc = (max: number) => z.array(z.object({ locale: z.string().max(10), value: z.string().max(max) })).max(20)
export const bioItemSchema = z.object({ title: loc(300), meta: loc(200), text: loc(4000) })
export const bioSectionSchema = z.object({
  slug: z.string().trim().min(1, 'Required').max(40).regex(/^[a-z0-9-]+$/, 'Lowercase letters, digits and - only'),
  layout: z.enum(['text', 'timeline', 'cards', 'chips', 'list', 'quotes', 'gallery', 'contact']),
  visible: z.boolean(),
  title: loc(120),
  body: loc(6000),
  items: z.array(bioItemSchema).max(60),
})
export const bioSchema = z.object({
  enabled: z.boolean(),
  name: z.string().trim().max(80),
  fullName: z.string().trim().max(120),
  headline: loc(200),
  intro: loc(2000),
  facts: z.array(z.object({ label: loc(60), value: loc(160) })).max(20),
  sections: z.array(bioSectionSchema).max(30),
  contacts: z.array(z.object({ kind: z.enum(['email', 'telegram', 'phone', 'whatsapp', 'website']), label: z.string().trim().max(60), value: z.string().trim().min(1, 'Required').max(200) })).max(20),
  captions: z.array(loc(200)).max(40),   // the gallery photos' captions, in order (the photos themselves are uploaded one by one)
})
export type BioForm = z.infer<typeof bioSchema>
export type BioSectionForm = z.infer<typeof bioSectionSchema>
export type BioItemForm = z.infer<typeof bioItemSchema>

/* ---------- storage services (Settings → Storage) ---------- */
export const STORAGE_PROVIDERS = [
  { value: 'r2', label: 'Cloudflare R2', endpoint: 'https://<account id>.r2.cloudflarestorage.com', region: 'auto', hint: 'R2 → Manage API tokens → Object Read & Write on this bucket. No download fees.' },
  { value: 'b2', label: 'Backblaze B2', endpoint: 'https://s3.<region>.backblazeb2.com', region: 'e.g. eu-central-003 (in the bucket’s endpoint)', hint: 'Bucket → Endpoint shows the address. Keys: Application Keys → Add a key with Read and Write on this bucket.' },
  { value: 'wasabi', label: 'Wasabi', endpoint: 'https://s3.<region>.wasabisys.com', region: 'e.g. eu-central-1', hint: 'Access Keys → Create new access key.' },
  { value: 'aws', label: 'Amazon S3', endpoint: 'https://s3.<region>.amazonaws.com', region: 'e.g. eu-west-1', hint: 'An IAM user limited to this bucket.' },
  { value: 'spaces', label: 'DigitalOcean Spaces', endpoint: 'https://<region>.digitaloceanspaces.com', region: 'e.g. fra1', hint: 'API → Spaces Keys.' },
  { value: 'other', label: 'Other (S3-compatible)', endpoint: 'https://…', region: 'as the service says, often auto', hint: 'MinIO, Scaleway, OVH, IDrive e2… anything that speaks S3.' },
] as const
export const storageLocationSchema = z.object({
  lid: z.string().max(20).nullable(),   // null = new
  name: z.string().trim().min(1, 'Required').max(60),
  provider: z.enum(['b2', 'r2', 'wasabi', 'aws', 'spaces', 'other']),
  endpoint: z.string().trim().url('A full address, starting with https://').refine((v) => /^https?:\/\//.test(v) && !v.includes('<'), 'Fill in the address (replace the <…> part)').max(300),
  region: z.string().trim().max(60),
  bucket: z.string().trim().min(3, 'Required').max(63).regex(/^[a-zA-Z0-9.\-_]+$/, 'Letters, numbers, dots and dashes only'),
  accessKeyId: z.string().trim().min(1, 'Required').max(200),
  secret: z.string().max(300),   // empty when editing = keep the saved one
  publicUrl: z.union([z.literal(''), z.string().trim().url('A full address, starting with https://').max(300)]),
  pathStyle: z.boolean(),
})
export type StorageLocationForm = z.infer<typeof storageLocationSchema>

/* Settings → Email (src/chat/mail.ts) */
export const emailSettingsSchema = z.object({
  enabled: z.boolean(),
  host: z.string().trim().max(200).regex(/^[a-zA-Z0-9.\-]*$/, 'A server name like smtp.example.com'),
  port: z.number({ error: 'A port number' }).int().min(1, 'A port number').max(65535),
  security: z.enum(['starttls', 'ssl', 'none']),
  user: z.string().trim().max(200),
  password: z.string().max(500),   // empty when editing = keep the saved one
  fromName: z.string().trim().max(80),
  fromAddress: z.union([z.literal(''), z.string().trim().email('An email address').max(200)]),
  replyTo: z.union([z.literal(''), z.string().trim().email('An email address').max(200)]),
})
export type EmailSettingsForm = z.infer<typeof emailSettingsSchema>
