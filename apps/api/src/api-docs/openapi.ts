/*
 * The API's description in OpenAPI 3.1, for the Swagger page (GET /docs), Postman / Bruno, and the mobile app's Dart client
 * (generated from it: pnpm api:docs). One entry per action below, kept in step with src/app/chat-api/[action]/route.ts:
 *  - an action the server has but this list lacks is caught by `undocumented` (checked by the docs route and by pnpm api:check);
 *  - shapes are defined once in ./schemas.ts and referenced here;
 *  - the errors of each action are read from the code (src/chat/service.ts) into ./errors.gen.ts by pnpm api:docs.
 * Full explanations (rules, limits, events) stay in docs/CHAT-MOBILE-API.md.
 */
import { arr, bool, bothOut, EVENTS, free, int, map, ms, nul, obj, oneOfStr, ref, NATIVE_PUSH_KINDS, SCHEMAS, SESSION_FIELDS, str, type Schema } from './schemas'
import { ACTION_ERRORS, COMMON_ERRORS, type DocError } from './errors.gen'

type Who = 'anyone' | 'member' | 'signed-in' | 'staff'
type Action = {
  name: string
  tag: string
  summary: string
  who: Who
  in?: Record<string, Schema>                          // JSON body fields (obj() language: 'x?' = optional)
  form?: Record<string, { type: 'string' | 'file'; description?: string; required?: boolean }>   // multipart upload
  out?: Record<string, Schema>                         // answer fields besides ok: true
  example?: Record<string, unknown>                    // request example (also the "Try it out" default)
  returns?: Record<string, unknown>                    // answer example
  notes?: string
  app?: boolean                                        // sign-in: send x-oc-client: app to get the token
  session?: boolean                                    // the answer is a Session (token)
}

const T = { account: 'Account and sign-in', messages: 'Messages', presence: 'Presence and receipts', people: 'People and private chats', groups: 'Groups and channels', admin: 'Groups and channels (admins)', push: 'Notifications', stickers: 'Stickers', staff: 'Team (staff)', sync: 'Sync (offline)', signin: 'Sign-in by code and devices', e2ee: 'End-to-end encryption', stories: 'Stories', calls: 'Calls', backup: 'Encrypted backup' }

/** actions the app may queue offline and retry: they take an `opId` and run once per account (src/chat/sync.ts) */
const RETRYABLE = new Set(['send', 'image', 'voice', 'video', 'doc', 'backup-put', 'sticker-send', 'react', 'pin-message', 'chat-timer', 'once-open', 'poll-vote', 'edit', 'remove', 'forward', 'report', 'profile', 'chat-prefs', 'chat-folders', 'my-teams', 'pm-policy', 'privacy', 'predict', 'file', 'story-post', 'story-reply', 'inbox-send', 'call-start'])
const OP_ID = 'run-once key, 8–64 of A-Z a-z 0-9 _ -: a retry with the same opId gets the first answer (with `replayed: true`) instead of running again; 409 while the first is still running'

const roomTarget = { 'room?': str('lounge · a match id · g:<roomId>'), 'pmTo?': str('the other member\'s id (private chat)'), 'dmTo?': str('help chat: a member sends their own id, the team the member\'s id') }
const roomFields = {
  name: str('2–40 characters'), 'description?': str(), 'rules?': str(),
  'kind?': oneOfStr(['group', 'channel']), 'join?': oneOfStr(['open', 'request', 'invite']), 'visibility?': oneOfStr(['public', 'members', 'hidden']),
  'preview?': bool('non-members can read before joining'), 'forward?': bool('messages can be forwarded'), 'contact?': bool('members see and can message each other (a new group: on)'),
  'post?': oneOfStr(['everyone', 'admins'], 'groups: who writes (default everyone)'), 'links?': oneOfStr(['everyone', 'admins'], 'groups: who can send web links (default admins)'),
  'gradient?': str('linear-gradient(135deg, #RRGGBB, #RRGGBB)'), 'questions?': arr(ref('QuestionInput')), 'bannedWords?': arr(str()),
}
const nativeDevice = obj({ kind: oneOfStr(NATIVE_PUSH_KINDS), token: str('device token from Firebase / Apple / Expo (test: "test-<anything>")'), 'platform?': oneOfStr(['ios', 'android']), 'voip?': str('iPhones with kind apns: the PushKit (VoIP) token; incoming calls then ring through CallKit even when the app is closed (server: APNS_VOIP=on)'), 'draws?': bool('Android: the app draws message notifications itself, with a Reply button: they come as data only (docs/CHAT-MOBILE-API.md §8.7). Without it they come ready-made'), 'notes?': bool('Android: the app also draws the notifications about people (`kind` request and invite), with their picture: they come as data only too') })
const webSub = obj({ endpoint: str(), keys: obj({ p256dh: str(), auth: str() }) }, 'browsers only: the PushSubscription')

export const ACTIONS: Action[] = [
  // ---- account (API §8.1)
  { name: 'signup', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Create a member account and sign in', in: { name: str('2–24 characters, unique'), email: str(), password: str('8 or more characters'), 'gradient?': str('avatar colours; random when missing') }, example: { name: 'Ana', email: 'ana@example.com', password: 'password123', gradient: 'linear-gradient(135deg, #2F6FE0, #7CC242)' }, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 }, notes: 'Without `x-oc-client: app` only a cookie is set (website).' },
  { name: 'login', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Sign in with email and password', in: { email: str(), password: str() }, example: { email: 'ana@talkbie.test', password: 'talkbie-test-1' }, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 }, notes: '8 wrong tries → locked 10 minutes (429). Copy `token` into **Authorize** to try the signed-in actions.' },
  { name: 'refresh', tag: T.account, who: 'member', session: true, summary: 'New token for the same sign-in (a new lifetime)', in: {}, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 } },
  { name: 'logout', tag: T.account, who: 'anyone', summary: 'Sign out (ends the session on the server: the token stops working)', in: {}, notes: 'App: call push-unsubscribe first.' },
  { name: 'profile', tag: T.account, who: 'member', summary: 'Change my name / @username / about / colours, or remove my photo', in: { 'name?': str(), 'username?': str('3–20: a–z, 0–9, _; starts with a letter; unique (an @ in front is ignored)'), 'about?': str('≤ 140'), 'gradient?': str(), 'removePhoto?': bool() }, example: { name: 'Ana B', gradient: 'linear-gradient(135deg, #2F6FE0, #7CC242)', removePhoto: false } },
  { name: 'avatar', tag: T.account, who: 'member', summary: 'Upload my profile photo', form: { file: { type: 'file', required: true, description: 'jpeg/png/webp/gif/heic/heif/avif ≤ 5 MB' } }, out: { avatarUrl: nul(str()) }, returns: { avatarUrl: '/api/media/file/…' } },
  { name: 'rules', tag: T.account, who: 'member', summary: 'Record that the member agreed to the Terms and agreements (the sign-up checkbox calls it; nothing is blocked on it)', in: {} },
  { name: 'seen', tag: T.account, who: 'signed-in', summary: 'Update my "last seen"', in: {} },
  { name: 'delete-account', tag: T.account, who: 'member', summary: 'Delete my account for good', in: { confirm: oneOfStr(['DELETE'], 'the word, as a last check') }, example: { confirm: 'DELETE' }, notes: 'Signs out. Rooms I own pass to an admin (else the longest member; empty rooms are archived); requests, push sign-ups, stickers and receipts go; my messages stay as "Deleted account".' },
  { name: 'teams', tag: T.account, who: 'anyone', summary: 'Teams known from the matches (to pick the ones I follow)', in: { 'q?': str('part of a name') }, out: { teams: arr(ref('Team')) }, example: { q: 'harb' } },
  { name: 'my-teams', tag: T.account, who: 'member', summary: 'Replace the teams I follow (≤ 30)', in: { teams: arr(str('team name')) }, out: { teams: arr(str()) }, example: { teams: ['Harbour City'] }, notes: '`hello.me.teams` carries them.' },
  { name: 'predict', tag: T.messages, who: 'member', summary: 'Predict who wins a match (until kick-off; change it any time before)', in: { match: str('match id'), pick: oneOfStr(['home', 'draw', 'away']) }, out: { match: ref('PredictionMatch') }, example: { match: '<matchId>', pick: 'home' }, notes: '+10 points when right, settled once the match is over.' },
  { name: 'predictions', tag: T.messages, who: 'anyone', summary: "A match's poll, and/or my record", in: { 'match?': str('match id'), 'me?': bool('members: my points, streak and last 20') }, out: { 'match?': ref('PredictionMatch'), 'me?': ref('PredictionRecord') }, example: { match: '<matchId>', me: true } },
  { name: 'chat-folders', tag: T.account, who: 'member', summary: 'Replace my chat folders (≤ 10)', in: { folders: arr(obj({ id: str('a-z 0-9, ≤ 12'), name: str('≤ 24'), rooms: arr(str('app conversation id')) })) }, out: { folders: arr(ref('Folder')) }, example: { folders: [{ id: 'away', name: 'Away days', rooms: ['g:<roomId>', 'pm:<memberId>'] }] }, notes: 'The whole list each time (create · rename · delete · move a chat). `hello.me.folders` carries it.' },
  { name: 'chat-prefs', tag: T.account, who: 'member', summary: 'Pin a chat to the top (≤ 5) or archive it', in: { room: str('app conversation id: lounge · support · <matchId> · g:<id> · pm:<memberId>'), 'pin?': bool(), 'archive?': bool() }, out: { pinned: arr(str()), archived: arr(str()) }, example: { room: 'g:<roomId>', pin: true }, notes: 'Kept on the account (every phone); `hello.me` carries both lists. Pinning takes a chat out of the archive and the other way round.' },
  { name: 'pm-policy', tag: T.account, who: 'member', summary: 'Who may start a private chat with me', in: { policy: oneOfStr(['request', 'everyone', 'nobody']) }, out: { policy: oneOfStr(['request', 'everyone', 'nobody']) }, example: { policy: 'request' } },
  { name: 'privacy', tag: T.account, who: 'member', summary: 'Last seen, online and read receipts', in: { 'seen?': oneOfStr(['everyone', 'contacts', 'nobody'], 'who sees when I am online, typing or was last here'), 'readReceipts?': bool('private chats: tell when I have read') }, out: { seen: oneOfStr(['everyone', 'contacts', 'nobody']), readReceipts: bool() }, example: { seen: 'contacts' }, notes: 'Both work both ways: hide yours and you don\'t see theirs. The server leaves hidden people out of `peers` / `peersDelta` and gives `lastSeen` 0; a `read` receipt becomes `delivered` when either side has them off. Groups always tell who has read; the team always sees who is online. `hello.me` carries both.' },
  { name: 'forgot', tag: T.account, who: 'anyone', summary: 'Ask the team to approve a password reset', in: { email: str(), 'note?': str('for the team, ≤ 500') }, out: { id: str(), token: str('secret: keep it on the device') }, example: { email: 'ana@talkbie.test', note: 'I changed phone' }, notes: 'Keep `{id, token}` on the device: only it can finish. 3 a day per email.' },
  { name: 'reset-status', tag: T.account, who: 'anyone', summary: 'How a reset request is going', in: { id: str(), token: str() }, out: { status: oneOfStr(['pending', 'approved', 'denied', 'done', 'expired']), email: str() }, example: { id: '<id>', token: '<secret>' } },
  { name: 'reset', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Set the new password after approval (signs in)', in: { id: str(), token: str(), password: str('8 or more') }, example: { id: '<id>', token: '<secret>', password: 'newpassword1' } },
  // ---- messages (§8.2)
  { name: 'send', tag: T.messages, who: 'signed-in', summary: 'Send a text message', in: { text: str('"" when `cipher` is given'), ...roomTarget, 'reply?': obj({ id: str() }), 'clientId?': str('your optimistic id, echoed in the `msg` event'), 'sentAt?': int('ms: when it was written on the phone (it may have waited for the network); shown to its author instead of `ts`'), 'preview?': str('a link of the text whose preview goes with the message (`link-preview`)'), 'cipher?': ref('Cipher'), 'file?': str('an encrypted attachment\'s id (`file`), with `cipher`'), 'once?': bool('with `cipher` and `file` (kind image): a view-once photo'), 'poll?': obj({ 'options?': arr(str(), '2–12 answers, ≤ 100 characters, no two the same; absent with `cipher` (they are inside it)'), 'multi?': bool('several answers allowed') }, 'a poll: `text` is the question (≤ 250)'), 'loc?': ref('Place'), 'contact?': obj({ uid: str('myself, or someone I chat with') }, 'a TalkBie contact (API §8.20)'), 'gif?': ref('Gif') }, out: { id: str('message id') }, example: { text: 'Hello 👋', room: 'lounge', clientId: 'c-123' }, notes: 'Target: one of `room` · `pmTo` · `dmTo` (API §4). End-to-end encrypted (§8.12): `cipher` instead of `text`, only to `pmTo` or an encrypted group (`room` g:<id>); the server adds `cipher.d`.' },
  { name: 'image', tag: T.messages, who: 'signed-in', summary: 'Send a picture', form: { file: { type: 'file', required: true, description: '≤ 10 MB' }, text: { type: 'string', description: 'caption' }, room: { type: 'string', description: 'or pmTo / dmTo' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, sentAt: { type: 'string', description: 'ms: when it was written on the phone' }, reply: { type: 'string', description: 'JSON: {"id":"…"}' }, batch: { type: 'string', description: 'album id, same for photos sent together' } }, out: { id: str() } },
  { name: 'video', tag: T.messages, who: 'signed-in', summary: 'Send a video', form: { file: { type: 'file', required: true, description: 'mp4 / mov / webm / 3gp ≤ 64 MB (compressed by the phone); its contents must really be a video' }, duration: { type: 'string', required: true, description: 'seconds, ≤ 120' }, width: { type: 'string' }, height: { type: 'string' }, thumb: { type: 'file', description: 'its first frame (≤ 1 MB picture): becomes a tiny blurred preview' }, text: { type: 'string', description: 'caption' }, sha256: { type: 'string', description: 'of the file (hex): checked, refused when it differs' }, room: { type: 'string', description: 'or pmTo / dmTo' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, sentAt: { type: 'string', description: 'ms: when it was written on the phone' }, reply: { type: 'string', description: 'JSON: {"id":"…"}' }, fwd: { type: 'string', description: '"true": a forwarded copy (shows "Forwarded")' } }, out: { id: str() }, notes: 'Who may: as for pictures (private chats when Chat settings → Private chats → Pictures is on; shared rooms with the role right). Rooms whose media rule is "none" take none. End-to-end encrypted chats: upload it with `file` (kind video) instead.' },
  { name: 'doc', tag: T.messages, who: 'signed-in', summary: 'Send a document', form: { file: { type: 'file', required: true, description: 'PDF, Word, Excel, PowerPoint, OpenDocument, text, CSV, RTF ≤ 50 MB; its contents must match its type' }, name: { type: 'string', description: 'file name to show (cleaned: no folders, ≤ 120 characters)' }, text: { type: 'string', description: 'caption' }, sha256: { type: 'string', description: 'of the file (hex): checked' }, room: { type: 'string', description: 'or pmTo / dmTo' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, sentAt: { type: 'string', description: 'ms: when it was written on the phone' }, reply: { type: 'string', description: 'JSON: {"id":"…"}' }, fwd: { type: 'string', description: '"true": a forwarded copy (shows "Forwarded")' } }, out: { id: str() }, notes: 'Same rules as `video`. Encrypted chats: `file` with kind doc.' },
  { name: 'voice', tag: T.messages, who: 'signed-in', summary: 'Send a voice message', form: { file: { type: 'file', required: true, description: 'webm/ogg/mp4/m4a/aac/mpeg ≤ 4 MB' }, duration: { type: 'string', required: true, description: 'seconds' }, peaks: { type: 'string', description: 'JSON array of 0–100, ≤ 64 values' }, room: { type: 'string' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, sentAt: { type: 'string', description: 'ms: when it was written on the phone' }, reply: { type: 'string' } }, out: { id: str() } },
  { name: 'sticker-send', tag: T.messages, who: 'signed-in', summary: 'Send a sticker on its own', in: { url: str('as `config.stickers` (the team\'s) or `stickers` (mine) give it'), ...roomTarget, 'reply?': obj({ id: str() }), 'clientId?': str(), 'sentAt?': int('ms: when it was written on the phone (it may have waited for the network); shown to its author instead of `ts`') }, out: { id: str('message id') }, example: { url: '/api/media/file/goal.webp', room: 'lounge', clientId: 'c-124' }, notes: 'Same rules as `send`. Other addresses are refused.' },
  { name: 'react', tag: T.messages, who: 'member', summary: 'React to a message (one per person)', in: { id: str(), key: str('love · like · laugh · wow · sad · pray · fire · clap · goal, or any one emoji (❤️ and the others of these are kept under their name)'), on: bool() }, example: { id: '<messageId>', key: 'goal', on: true } },
  { name: 'chat-timer', tag: T.messages, who: 'signed-in', summary: 'Disappearing messages: how long new messages stay in a chat', in: { room: str('pm:<uid> · g:<id>'), seconds: int('0 (off) · 86400 · 604800 · 7776000') }, out: { timer: int('as it is now') }, example: { room: 'pm:<uid>', seconds: 604800 }, notes: 'Either person of a private chat; in a group its admins (not channels). New messages get `exp`; those already sent stay. Everyone gets a line in the chat (`note`) and the new time (`pm` / `groups` event).' },
  { name: 'once-open', tag: T.messages, who: 'member', summary: 'Open a view-once photo (one time)', in: { id: str() }, out: {}, example: { id: '<messageId>' }, notes: 'First download and decrypt the photo, then call this, and show the photo only when it answers ok. 410: already opened, or over. When everyone has opened it (a private chat: the other person) the file and the sealed message are erased. The sender can\'t open it.' },
  { name: 'poll-vote', tag: T.messages, who: 'member', summary: 'Vote in a poll, change my vote or take it back', in: { id: str(), 'choice?': arr(int(), 'the answers I choose, all of them (0 = the first); [] takes my vote back'), 'sealed?': str('an encrypted poll: my vote, sealed with the poll\'s key (API §8.12)') }, out: {}, example: { id: '<messageId>', choice: [1] }, notes: 'Members of the chat. One answer unless the poll has `multi`. The message comes again (`msg` event, `sync`) with the new `poll.votes`; votes close together arrive as one.' },
  { name: 'pin-message', tag: T.messages, who: 'signed-in', summary: 'Pin a message at the top of its chat, or take it down', in: { id: str(), on: bool() }, out: { pin: nul(ms('since when; null = not pinned')) }, example: { id: '<messageId>', on: true }, notes: 'For everyone in the chat. Who: both people of a private chat, a member in the help chat, a group\'s or channel\'s admins, the team. At most 3: a new one takes the place of the oldest. The message comes again (`msg` event, `sync`) with `pin`. Not calls or match events.' },
  { name: 'pins', tag: T.messages, who: 'anyone', summary: 'The pinned messages of a chat', in: { room: str('app conversation id') }, out: { list: arr(ref('Message'), 'newest pin first'), profiles: ref('Profiles') }, notes: 'Ask when a chat opens: a pinned message may be older than what the phone holds.' },
  { name: 'edit', tag: T.messages, who: 'signed-in', summary: 'Change the text of my message (within an hour)', in: { id: str(), text: str('the new text; same rules as `send` ("" with `cipher`)'), 'cipher?': ref('Cipher') }, out: { edited: nul(int('ms: when; null when nothing changed')) }, example: { id: '<messageId>', text: 'Row F, gate 3' }, notes: 'Not forwarded copies or match events. Everyone gets the message again as a `msg` event with `edited`. The version before is kept (`message-edits`); a link preview goes when its link is no longer in the text.' },
  { name: 'translate', tag: T.messages, who: 'signed-in', summary: 'A message of an open room in another language', in: { id: str('message id'), to: str('a `code` of `config.translate.langs`'), 'locale?': str('the language of `name`') }, out: { text: str('the translation'), from: str('the language it was in, as Google sees it ("rn"); "" when unknown'), name: str('that language\'s name in `locale`') }, example: { id: '<messageId>', to: 'en', locale: 'en' }, returns: { text: 'Who is going to the bar on 5th?', from: 'rn', name: 'Kirundi' }, notes: 'By Google: show "Google Translate" with it. Only the lounge, match rooms, channels and groups without end-to-end encryption; private chats, the help chat and encrypted groups → 403 (the phone translates those itself). 30 a minute per person; a monthly limit for everyone → 429.' },
  { name: 'message-edits', tag: T.messages, who: 'signed-in', summary: 'Earlier versions of an edited message', in: { id: str('message id') }, out: { versions: arr(obj({ at: ms('when that version was written'), 'text?': str(), 'cipher?': ref('Cipher') }), 'newest first, at most 20') }, notes: 'For anyone who can read the message. Encrypted messages: each version is the sealed form it had. Deleting the message deletes them.' },
  { name: 'link-preview', tag: T.messages, who: 'signed-in', summary: 'Preview of a link (title, description, small picture)', in: { url: str('http(s) address') }, out: { preview: nul(obj({ url: str(), 'title?': str(), 'desc?': str(), 'site?': str(), 'image?': str('WebP data URL, at most 640 px and 40 KB'), 'w?': int('width of the picture'), 'h?': int('height of the picture') })), 'unsafe?': bool('a known dangerous site, or an address that leads to one: don\'t send it') }, notes: 'Fetched by the server (never by the people in the chat) and kept a day. Private / local addresses, other ports and non-pages give null. At most 20 a minute. In encrypted chats the phone puts the preview inside the sealed message; elsewhere `send` with `preview: "<url>"` attaches it (the address must be in the text; members may send links in an accepted private chat, and in a group where they are an admin or `links` is everyone; the team everywhere). An encrypted chat: the phone asks here before it seals a message with a link, and refuses an `unsafe` one; elsewhere `send` refuses it.' },
  { name: 'remove', tag: T.messages, who: 'signed-in', summary: 'Delete my message (staff: any)', in: { id: str() } },
  { name: 'report', tag: T.messages, who: 'member', summary: 'Report a message', in: { id: str(), 'reason?': oneOfStr(['selling', 'abuse', 'spam', 'scam', 'promo', 'other'], 'default other'), 'note?': str('a line for the team, ≤ 140'), 'plain?': str('an encrypted message: its text as the reporter\'s phone shows it, ≤ 500 (marked as the reporter\'s copy)') }, example: { id: '<messageId>', reason: 'selling' }, notes: 'The author never learns who reported it. A second report of the same message by the same member is ignored.' },
  { name: 'forward', tag: T.messages, who: 'signed-in', summary: 'Forward a message to up to 5 chats', in: { 'id?': str('one message'), 'ids?': arr(str(), 'or several of the same chat, in the order to send them', { maxItems: 30 }), to: arr(str('app conversation id'), undefined, { maxItems: 5 }) }, out: { sent: int('copies made (messages × chats)'), failed: arr(obj({ to: str('"" = that message can\'t be forwarded at all'), error: str() })) }, example: { id: '<messageId>', to: ['lounge', 'g:<roomId>'] } },
  // ---- sign-in by code (src/chat/auth.ts), linked devices (src/chat/devices.ts)
  { name: 'auth-start', tag: T.signin, who: 'anyone', summary: 'Ask for a sign-in code', in: { email: str(), device: ref('DeviceInput'), 'via?': oneOfStr(['email'], 'send it by email even if another device is signed in') }, out: { id: str('challenge id'), token: str('secret of this sign-in: keep it in memory, send it with every next step'), via: oneOfStr(['email', 'device'], 'device = the code is shown on the device signed in now'), email: str('the address, partly hidden'), expiresAt: ms('the code works until'), resendIn: int('seconds before auth-resend'), 'device?': obj({ name: str(), platform: nul(str()) }, 'where the code went (via device)') }, example: { email: 'ana@talkbie.test', device: { id: 'a1b2c3d4e5f6', name: 'Pixel 8', platform: 'android', app: '1.0.0' } }, notes: 'One main phone per account: if another device is signed in, the code appears there (event `authCode`, a notification), else it goes by email. The same answer for any email (accounts are not revealed). 6 a hour per email.' },
  { name: 'auth-resend', tag: T.signin, who: 'anyone', summary: 'Send the code again, or by email instead', in: { id: str(), token: str(), 'via?': oneOfStr(['email']) }, out: { via: oneOfStr(['email', 'device']), email: str(), expiresAt: ms(''), resendIn: int() }, example: { id: '<id>', token: '<token>', via: 'email' }, notes: 'A new code each time. Same place again: after a minute; switching to email: at once. 5 sends.' },
  { name: 'auth-status', tag: T.signin, who: 'anyone', summary: 'How the sign-in is going', in: { id: str(), token: str() }, out: { stage: oneOfStr(['code', 'password', 'name', 'devices']), via: oneOfStr(['email', 'device']), expiresAt: ms('') }, notes: 'Refused from the other device → 403 (auth.err.denied).' },
  { name: 'auth-verify', tag: T.signin, who: 'anyone', app: true, summary: 'Check the code', in: { id: str(), token: str(), 'code?': str('6 digits'), 'link?': str('or the sign-in link of the email (https://<site>/signin#<id>.<secret>), when the app was opened by it') }, out: { next: oneOfStr(['done', 'password', 'name', 'devices']), 'hint?': nul(str()), 'resetAt?': nul(ms('')), ...bothOut(), 'token?': str(), 'exp?': int(), 'name?': str(), 'isNew?': bool() }, example: { id: '<id>', token: '<token>', code: '123456' }, returns: { next: 'done', token: '<JWT>', exp: 1799688391, name: 'Ana' }, notes: '5 wrong codes (or links) end it. The email has the code and a link to the same challenge: Android App Links / iOS Universal Links open the app with it; the app sends the link here. `done`: signed in; the other device is signed out at once (`signedOut`), its notifications and encryption keys go. `devices` (only when the code was shown on the main phone and `device.link` was sent): ask "both, or only this one?" and send `auth-devices`.' },
  { name: 'auth-password', tag: T.signin, who: 'anyone', app: true, summary: 'Two-step password (after the code)', in: { id: str(), token: str(), password: str() }, out: { next: oneOfStr(['done', 'devices']), ...bothOut(), 'token?': str(), 'exp?': int(), 'name?': str() }, notes: '5 wrong in a row → locked an hour.' },
  { name: 'auth-password-forgot', tag: T.signin, who: 'anyone', summary: 'Forgot the two-step password: remove it in 7 days', in: { id: str(), token: str() }, out: { resetAt: nul(ms('then it is removed and the sign-in continues without it')) }, notes: 'The device signed in is warned (event `security`, notification, email) and can stop it.' },
  { name: 'auth-name', tag: T.signin, who: 'anyone', app: true, summary: 'New account: pick a username (signs in)', in: { id: str(), token: str(), name: str('2–24 characters, unique'), 'username?': str('@username; when left out one is made from the name'), 'about?': str('≤ 140'), 'gradient?': str() }, out: { next: oneOfStr(['done']), 'token?': str(), 'exp?': int(), 'name?': str(), 'isNew?': bool() }, example: { id: '<id>', token: '<token>', name: 'Ana' } },
  { name: 'auth-devices', tag: T.signin, who: 'anyone', app: true, summary: 'Use both devices, or only this one (signs in)', in: { id: str(), token: str(), both: bool('true: this device is linked to the main phone; false: it replaces it') }, out: { next: oneOfStr(['done']), 'token?': str(), 'exp?': int(), 'name?': str(), 'linked?': bool('linked: publish my keys, then wait for the main phone (`device-approve`)') }, notes: 'After `next: devices`. 409: too many linked devices, or the main phone signed out meanwhile.' },
  { name: 'device-approve', tag: T.signin, who: 'member', summary: 'Main phone: approve a linked device', in: { id: str('device id'), identityKey: str('the identity I signed, base64'), sig: str('XEdDSA signature (64 bytes, base64) by my identity key over the text `oc-link:v1:<uid>:<n>:` followed by its identity key (33 bytes)') }, out: {}, notes: 'After the person compared the 30 digits both devices show. Contacts then get `devicesChanged` and check the signature.' },
  { name: 'device-remove', tag: T.signin, who: 'member', summary: 'Main phone: sign a linked device out', in: { id: str('device id') }, out: {} },
  { name: 'auth-requests', tag: T.signin, who: 'member', summary: 'Codes waiting on this device (someone signing in elsewhere)', in: {}, out: { requests: arr(obj({ id: str(), code: str(), device: obj({ name: str(), platform: nul(str()) }), at: ms(''), expiresAt: ms('') })) }, notes: 'Also arrive live (`authCode`). Opened from the notification: call this.' },
  { name: 'device-key-set', tag: T.signin, who: 'member', summary: 'Give this device its key (a sign-in that began before keys existed)', in: { key: str('the public key: a P-256 point, 65 bytes (04 · x · y), base64url') }, out: {}, notes: 'Only once: a device that has a key keeps it (409). A new sign-in sends the key in `auth-start` (`device.key`) instead.' },
  { name: 'session-renew', tag: T.signin, who: 'anyone', app: true, summary: 'A new token from the device\'s proof, no code', in: { device: str('the device id'), at: ms('now, by the phone\'s clock (the server accepts ±5 minutes)'), sig: str('base64url of the 64 bytes r·s: ECDSA P-256 / SHA-256 over the text `oc-renew:v1:<device>:<at>`, signed with the private half of the key') }, out: { token: str(), exp: int(), name: str() }, example: { device: 'a1b2c3d4e5f6', at: 1799688391000, sig: '<signature>' }, returns: { token: '<JWT>', exp: 1799688391, name: 'Ana' }, notes: 'No sign-in needed: the proof is the sign-in. 401 = this phone is no longer the account\'s device (signed out, replaced by another phone, deleted): sign out here. 409 = the phone\'s clock is off (nothing is ended). 400 bad request. A proof works once. 30 a device in 10 minutes. The new token replaces the session.' },
  { name: 'auth-deny', tag: T.signin, who: 'member', summary: '"It wasn\'t me": refuse that sign-in', in: { id: str('challenge id') } },
  { name: 'devices', tag: T.signin, who: 'member', summary: 'This device, the others signed in, the earlier ones', in: {}, out: { current: nul(ref('Device')), others: arr(ref('OtherDevice'), 'signed in too'), max: int('linked devices allowed'), history: arr(ref('Device'), 'last 20') } },
  { name: 'security', tag: T.signin, who: 'member', summary: 'Security settings', in: {}, out: { email: nul(str()), twoStep: bool(), hint: nul(str()), resetAt: nul(ms('a pending removal of the two-step password')) } },
  { name: 'two-step-set', tag: T.signin, who: 'member', summary: 'Turn on / change the two-step password', in: { password: str('8 or more'), 'hint?': str('≤ 60, without the password'), 'current?': str('needed to change it') }, out: { twoStep: bool(), hint: nul(str()) } },
  { name: 'two-step-off', tag: T.signin, who: 'member', summary: 'Turn off the two-step password', in: { current: str() }, out: { twoStep: bool() } },
  { name: 'two-step-reset-cancel', tag: T.signin, who: 'member', summary: 'Stop a pending removal of the two-step password', in: {}, out: { resetAt: nul(ms('')) } },
  // ---- end-to-end encryption (src/chat/e2ee.ts)
  { name: 'keys-upload', tag: T.e2ee, who: 'member', summary: 'Publish my keys (identity, signed pre-key, one-time pre-keys)', in: { 'identityKey?': str('base64, 33 bytes (first time / new identity)'), 'registrationId?': int('1–16380'), 'signedPreKey?': obj({ keyId: int(), publicKey: str(), signature: str('64 bytes') }), 'preKeys?': arr(obj({ keyId: int(), publicKey: str() }), '≤ 100 per call, 200 kept') }, out: { identity: bool(), preKeys: int('held now'), signedPreKeyId: nul(int()), max: int(), n: int('this device\'s number: 1 = the main phone'), waiting: bool('linked, not approved by the main phone yet'), 'others?': int('how many other devices of mine there are (approved)'), 'toApprove?': nul(str('main phone: the id of a device waiting for its approval')) }, notes: 'Each device its own. A new identity drops its old pre-keys; the main phone\'s tells contacts (`keyChanged`) and signs linked devices out; a linked device\'s asks the main phone to approve it (`deviceLink`).' },
  { name: 'keys-count', tag: T.e2ee, who: 'member', summary: 'How many one-time pre-keys are left', in: {}, out: { identity: bool(), preKeys: int(), signedPreKeyId: nul(int()), max: int(), n: int('this device\'s number: 1 = the main phone'), waiting: bool('linked, not approved by the main phone yet'), 'others?': int('how many other devices of mine there are (approved)'), 'toApprove?': nul(str('main phone: the id of a device waiting for its approval')) } },
  { name: 'keys-devices', tag: T.e2ee, who: 'member', summary: 'Which devices members have', in: { uids: arr(str(), '≤ 201; me too: my other devices'), 'room?': str('g:<id> for an encrypted group') }, out: { devices: arr(obj({ uid: str(), n: int('1 = the main phone'), identityKey: str('base64'), 'linkSig?': str('n > 1: the main phone\'s signature of this identity: check it, or leave the device out') })) }, notes: 'Uses nothing up. Only devices their main phone approved. An identity that differs from the one kept: start a new session.' },
  { name: 'keys-get', tag: T.e2ee, who: 'member', summary: 'Key bundles to start sessions', in: { 'uid?': str(), 'uids?': arr(str(), '≤ 50 (a group\'s members)'), 'devices?': arr(str('<uid>.<n>'), '≤ 150: these devices instead of the main phones; check `linkSig` of n > 1'), 'room?': str('g:<id> when fetching for an encrypted group') }, out: { bundles: arr(ref('KeyBundle')), missing: arr(str('members without keys yet (an app without encryption)')) }, notes: 'Contacts (accepted private chat) or members of the same encrypted group. Each bundle uses up one pre-key.' },
  { name: 'inbox-send', tag: T.e2ee, who: 'member', summary: 'Leave a sealed box for a member (group sender key, session reset)', in: { to: str(), 'n?': int('which device of theirs (1)'), kind: oneOfStr(['senderkey', 'session', 'story', 'own', 'other'], 'own: for another device of mine'), 'room?': str('g:<id>: required for senderkey; story:<storyId>: required for story (the key of my encrypted story, to someone in its audience, contacts or not)'), body: str('sealed, base64, ≤ 64 KB') }, out: { id: str() } },
  { name: 'inbox', tag: T.e2ee, who: 'member', summary: 'My sealed boxes (oldest first, 200)', in: {}, out: { items: arr(ref('InboxItem')), more: bool() }, notes: 'Then inbox-ack them. Unclaimed ones go after 30 days.' },
  { name: 'inbox-ack', tag: T.e2ee, who: 'member', summary: 'Boxes taken (they go)', in: { ids: arr(str(), '≤ 200') }, out: { removed: int() } },
  { name: 'file', tag: T.e2ee, who: 'member', summary: 'Upload an encrypted attachment', form: { file: { type: 'file', required: true, description: 'encrypted bytes (application/octet-stream)' }, kind: { type: 'string', description: 'image · voice (≤ 16 MB) · video (≤ 64 MB) · doc (≤ 50 MB, default); +1 MB for the encryption' }, sha256: { type: 'string', description: 'of the encrypted bytes (hex): checked' }, pmTo: { type: 'string', description: 'private chat: the other member' }, room: { type: 'string', description: 'or an encrypted group: g:<id>' }, own: { type: 'string', description: '"true", instead of pmTo / room: for my other devices (the chats a new device gets), kept a day' } }, out: { id: str('give it to `send` as `file`'), url: nul(str()), size: int(), kind: str(), sha256: str('hex') }, notes: 'Not sent within a day: removed.' },
  // ---- stories (src/chat/stories.ts)
  { name: 'stories', tag: T.stories, who: 'member', summary: 'Stories of my contacts and mine', in: {}, out: { feed: arr(ref('StoryAuthor'), 'mine first, then unseen, newest first'), profiles: ref('Profiles') } },
  { name: 'stories-of', tag: T.stories, who: 'member', summary: 'One member\'s stories I may see (from their profile)', in: { uid: str() }, out: { items: arr(ref('StoryItem')), profiles: ref('Profiles') } },
  { name: 'story-post', tag: T.stories, who: 'member', summary: 'Post a story', form: { kind: { type: 'string', required: true, description: 'photo · video · text' }, file: { type: 'file', description: 'photo (jpeg/png/webp/heic ≤ 10 MB) or video (mp4/mov/webm ≤ 50 MB, ≤ 60 s, compressed by the phone)' }, thumb: { type: 'file', description: 'video: its first frame' }, text: { type: 'string', description: 'caption, or the text (≤ 700)' }, gradient: { type: 'string', description: 'text story background' }, font: { type: 'string', description: 'text story font: sans (default) · condensed · plex' }, overlay: { type: 'file', description: 'video: the drawings, text and stickers put on it, a transparent PNG of the video\'s shape (≤ 10 MB)' }, duration: { type: 'string', description: 'video seconds' }, audience: { type: 'string', description: 'contacts (default) · except (contacts but `people`) · everyone · selected' }, people: { type: 'string', description: 'JSON array of member ids (selected: who sees it; except: who doesn\'t)' }, sealed: { type: 'string', description: 'true: end-to-end encrypted (not for everyone): file / thumb are encrypted bytes, text and colours go in cipher' }, cipher: { type: 'string', description: 'sealed: JSON {"v":1,"b":"<base64 ≤ 16 KB>"}' }, sha256: { type: 'string', description: 'sealed: of the encrypted file (hex), checked' }, thumbSha256: { type: 'string', description: 'sealed: of the encrypted thumbnail (≤ 512 KB)' }, overlaySha256: { type: 'string', description: 'sealed: of the encrypted drawing on a video' }, hours: { type: 'string', description: '6 · 12 · 24 (default) · 48' }, replies: { type: 'string', description: 'false: no answers' } }, out: { id: str(), expiresAt: ms(''), 'viewers?': arr(str(), 'sealed: who may see it now: send each the story key (`inbox-send`, kind story, room story:<id>)') }, notes: 'At most 30 running. Same text rules as messages. The audience hears it live (`stories`), through sync and with a silent push (data kind: stories) that wakes the app to sync.' },
  { name: 'story-view', tag: T.stories, who: 'member', summary: 'I watched it (and maybe reacted)', in: { id: str(), 'reaction?': str('an emoji; "" removes it') }, notes: 'A new reaction notifies the author (data kind: storyReaction).' },
  { name: 'story-settings', tag: T.stories, who: 'member', summary: 'My muted authors and the people I hide my stories from', in: {}, out: { muted: arr(str()), hidden: arr(str()), profiles: ref('Profiles') } },
  { name: 'story-mute', tag: T.stories, who: 'member', summary: 'Mute / unmute someone\'s stories', in: { uid: str(), on: bool('false: unmute') }, out: { muted: arr(str()) }, notes: 'Muted authors stay in the feed, last, marked `muted`.' },
  { name: 'story-hide', tag: T.stories, who: 'member', summary: 'Hide my stories from people', in: { 'uids?': arr(str(), 'the whole list (replaces it)'), 'uid?': str('or one person'), 'on?': bool('with uid; false: show again') }, out: { hidden: arr(str()) }, notes: 'Applies at once to running stories too.' },
  { name: 'story-viewers', tag: T.stories, who: 'member', summary: 'Who saw my story', in: { id: str() }, out: { viewers: arr(obj({ uid: str(), at: ms(''), reaction: nul(str()) })), total: int(), profiles: ref('Profiles') } },
  { name: 'story-reply', tag: T.stories, who: 'member', summary: 'Answer a story (in our private chat)', in: { id: str('story id'), text: str(), 'clientId?': str() }, out: { id: str('message id') } },
  { name: 'story-delete', tag: T.stories, who: 'member', summary: 'Delete my story', in: { id: str() } },
  // ---- calls (src/chat/calls.ts)
  { name: 'ice', tag: T.calls, who: 'member', summary: 'STUN / TURN servers', in: {}, out: { iceServers: arr(ref('IceServer')) } },
  { name: 'call-start', tag: T.calls, who: 'member', summary: 'Call a contact', in: { to: str('member id (accepted private chat)'), kind: oneOfStr(['voice', 'video']), sdp: str('the WebRTC offer'), 'adds?': bool('my app can go on in a call of several people (callMoved)') }, out: { id: str(), status: oneOfStr(['ringing', 'busy']), iceServers: arr(ref('IceServer')) }, notes: 'The callee gets `call` and a ringing notification. 45 s without an answer → missed.' },
  { name: 'call-get', tag: T.calls, who: 'member', summary: 'A call as it is now (app opened from the ringing notification)', in: { id: str() }, out: { call: ref('CallInfo'), 'sdp?': nul(str('the offer, while it rings (callee)')), 'candidates?': arr(ref('IceCandidate')), 'moved?': str('people were added: it goes on in this group call'), iceServers: arr(ref('IceServer')), profiles: ref('Profiles') } },
  { name: 'call-ring', tag: T.calls, who: 'member', summary: 'Callee: my phone is ringing', in: { id: str() } },
  { name: 'call-answer', tag: T.calls, who: 'member', summary: 'Callee: pick up', in: { id: str(), sdp: str('the WebRTC answer'), 'adds?': bool('my app can go on in a call of several people (callMoved)') }, out: { iceServers: arr(ref('IceServer')) } },
  { name: 'call-ice', tag: T.calls, who: 'member', summary: 'Pass connection candidates to the other phone', in: { id: str(), candidates: arr(ref('IceCandidate'), '≤ 20') } },
  { name: 'call-update', tag: T.calls, who: 'member', summary: 'New offer / answer during the call', in: { id: str(), sdp: str(), sdpType: oneOfStr(['offer', 'answer']), 'kind?': oneOfStr(['voice', 'video']) } },
  { name: 'call-end', tag: T.calls, who: 'member', summary: 'Hang up / decline / cancel', in: { id: str(), 'reason?': oneOfStr(['hangup', 'decline', 'busy', 'failed']) }, out: { status: str(), duration: int('seconds') } },
  { name: 'call-add', tag: T.calls, who: 'member', summary: 'Add contacts to our call: it becomes a call of several people without a group', in: { id: str(), uids: arr(str(), 'my contacts; 8 people at most in all'), 'cam?': bool('my camera is on'), 'mic?': bool('false: I am muted') }, out: { call: ref('GroupCall'), sid: str('my visit: send it with every gcall action'), busy: arr(str(), 'not rung: in another call'), iceServers: arr(ref('IceServer')), profiles: ref('Profiles') }, notes: 'The other phone gets `callMoved` and offers to me. 409: full, everybody asked is busy, or the other app is too old. 403: not my contact.' },
  { name: 'calls', tag: T.calls, who: 'member', summary: 'My call history (50 a page)', in: { 'before?': ms('older than') }, out: { calls: arr(ref('CallInfo')), 'groups?': arr(ref('GroupCallInfo'), 'group calls of the same stretch of time'), more: bool(), profiles: ref('Profiles') } },
  { name: 'calls-delete', tag: T.calls, who: 'member', summary: 'Remove calls from my history', in: { ids: arr(str(), '≤ 100') }, out: { removed: int() } },
  // ---- calls in a group (src/chat/group-calls.ts)
  { name: 'gcall-start', tag: T.calls, who: 'member', summary: 'Start a call in a group, or go into the one that is on', in: { room: str('g:<roomId>: a group I may write in (not a channel)'), kind: oneOfStr(['voice', 'video']) }, out: { call: ref('GroupCall'), sid: str('my visit: send it with every gcall action'), iceServers: arr(ref('IceServer')), profiles: ref('Profiles') }, notes: 'Members get `gcall`; phones ring in groups of up to 32. The newcomer makes a WebRTC offer to everyone already in `call.people`.' },
  { name: 'gcall-join', tag: T.calls, who: 'member', summary: 'Go into a group call', in: { id: str(), 'video?': bool('with my camera (off when 4 are on already)') }, out: { call: ref('GroupCall'), sid: str(), iceServers: arr(ref('IceServer')), profiles: ref('Profiles') }, notes: '409: full (8 people), or I am in another call. 410: over.' },
  { name: 'gcall-get', tag: T.calls, who: 'member', summary: 'A group call as it is now', in: { id: str() }, out: { call: ref('GroupCall'), profiles: ref('Profiles') } },
  { name: 'gcall-signal', tag: T.calls, who: 'member', summary: 'Pass WebRTC details to one person in the call', in: { id: str(), sid: str(), to: str('member id'), toSid: str('their visit'), 'sdp?': str(), 'sdpType?': oneOfStr(['offer', 'answer']), 'candidates?': arr(ref('IceCandidate'), '≤ 20') }, out: { sent: bool('false: they left or came back with a new visit') } },
  { name: 'gcall-set', tag: T.calls, who: 'member', summary: 'My camera or microphone went on or off', in: { id: str(), sid: str(), 'cam?': bool(), 'mic?': bool() }, out: { call: ref('GroupCall') }, notes: '409: 4 cameras are on already.' },
  { name: 'gcall-beat', tag: T.calls, who: 'member', summary: 'I am still in the call (every 20 s)', in: { id: str(), sid: str() }, out: { gone: bool('this visit is over: join again if the call is on'), 'call?': ref('GroupCall') }, notes: 'A phone silent for 60 s is taken out.' },
  { name: 'gcall-leave', tag: T.calls, who: 'member', summary: 'Hang up: who started the call ends it for everybody, anyone else only leaves (the last one out ends it)', in: { id: str(), sid: str(), 'stay?': bool('nobody hung up (no connection, alone too long): the call goes on for the others, even if I started it') } },
  { name: 'gcall-add', tag: T.calls, who: 'member', summary: 'Add contacts to a call without a group', in: { id: str(), sid: str(), uids: arr(str()) }, out: { call: ref('GroupCall'), busy: arr(str(), 'not rung: in another call') }, notes: 'Their phones ring for 45 s. 403: a call in a group.' },
  { name: 'gcall-decline', tag: T.calls, who: 'member', summary: 'I was asked into a call without a group and do not come', in: { id: str() }, notes: 'In a group it changes nothing.' },
  // ---- encrypted backup (src/chat/backup.ts)
  { name: 'backup-put', tag: T.backup, who: 'member', summary: 'Upload my encrypted backup (replaces the old one)', form: { file: { type: 'file', required: true, description: 'encrypted by the phone (application/octet-stream) ≤ 100 MB' }, keyCheck: { type: 'string', required: true, description: 'made from the backup password: tells a wrong password before downloading' }, meta: { type: 'string', description: 'JSON ≤ 4 KB (counts, app version)' }, version: { type: 'string', description: 'format version' }, sha256: { type: 'string', description: 'of the encrypted file (hex): checked, refused when it differs' } }, out: { at: ms(''), size: int(), sha256: str('hex') } },
  { name: 'backup-info', tag: T.backup, who: 'member', summary: 'Is there a backup', in: {}, out: { backup: nul(obj({ url: nul(str('download (only I can)')), size: int(), at: ms(''), version: int(), meta: free('as uploaded'), keyCheck: nul(str()), sha256: nul(str('of the encrypted file (hex): check after download')) })) } },
  { name: 'backup-delete', tag: T.backup, who: 'member', summary: 'Delete my backup', in: {} },
  // ---- sync (local-first)
  { name: 'sync', tag: T.sync, who: 'anyone', summary: 'What changed since my cursor (pull)', in: { cursor: int('`hello.cursor`, then the `cursor` of the last answer'), 'limit?': int('changes per page, 20–300 (default 300)') }, out: { cursor: int('keep it for the next pull'), more: bool('true → pull again at once'), 'reset?': bool('true → too old or unknown: drop the local copy, take `hello` again, keep `cursor`'), 'messages?': arr(ref('Message'), 'new or changed, as now'), 'deleted?': arr(obj({ id: str(), room: nul(str('stored room id: lounge · a match id · g:<id> · pm:<a>:<b> · dm:<uid>')) })), 'profiles?': ref('Profiles'), 'me?': ref('Me'), 'pms?': arr(ref('PmRel'), 'all my private chats (sent whole when one changed)'), 'groups?': arr(ref('Group'), 'all my groups (sent whole when one changed)'), 'matches?': arr(ref('Match'), 'the board (sent whole when it changed)'), 'stories?': bool('stories changed: ask `stories`'), 'inbox?': bool('sealed boxes waiting: ask `inbox`'), 'keyChanged?': arr(str('member id'), 'their encryption identity changed: start new sessions'), 'devicesChanged?': arr(str('member id'), 'their linked devices changed (me too): ask `keys-devices`'), 'calls?': bool('call history changed: ask `calls`') }, example: { cursor: 1234 }, returns: { cursor: 1240, more: false, messages: [], deleted: [] }, notes: 'Changes younger than 2 seconds wait for the next pull. Kept 14 days: older cursors get `reset`. Meant for coming back online and for the background; the live stream stays the fast path.' },
  { name: 'history', tag: T.messages, who: 'anyone', summary: 'Older messages of a conversation (40 per page)', in: { room: str('app conversation id'), before: int('ms: messages older than this (the oldest one you hold; required)') }, out: { list: arr(ref('Message')), more: bool(), profiles: ref('Profiles') }, example: { room: 'lounge', before: 1765500000000 } },
  { name: 'profiles', tag: T.messages, who: 'anyone', summary: 'Names and avatars of people (≤ 200 ids)', in: { ids: arr(str(), undefined, { maxItems: 200 }) }, out: { profiles: ref('Profiles') } },
  // ---- presence (§8.3)
  { name: 'presence', tag: T.presence, who: 'anyone', summary: 'Which conversation is on screen, typing', in: { conn: str('`conn` from hello'), room: nul(str()), 'typing?': bool() }, example: { conn: '<conn from hello>', room: 'lounge', typing: false }, notes: '`room: null` when the app goes to the background (else no notifications for that chat). Send at least every 60 s.' },
  { name: 'receipt', tag: T.presence, who: 'signed-in', summary: 'Delivered / read positions', in: { items: arr(obj({ room: str(), kind: oneOfStr(['delivered', 'read']), ts: int('ms') }), undefined, { maxItems: 50 }) }, example: { items: [{ room: 'pm:<memberId>', kind: 'read', ts: 1765500000000 }] } },
  // ---- people (§8.4)
  { name: 'people', tag: T.people, who: 'signed-in', summary: 'Search members by username (≥ 2 letters)', in: { q: str(), 'room?': str('room id, when an admin looks for people to invite') }, out: { people: arr(ref('Person')), 'profiles?': ref('Profiles') }, example: { q: 'an' } },
  { name: 'chat-request', tag: T.people, who: 'member', summary: 'Ask someone for a private chat', in: { to: str('member id'), 'note?': str() }, out: { status: oneOfStr(['pending-out', 'accepted']) }, example: { to: '<memberId>', note: 'Hi, fellow Arsenal fan!' } },
  { name: 'chat-respond', tag: T.people, who: 'member', summary: 'Accept / decline / cancel / block / unblock', in: { uid: str(), action: oneOfStr(['accept', 'decline', 'cancel', 'block', 'unblock']) } },
  // ---- groups, members (§8.5)
  { name: 'groups', tag: T.groups, who: 'anyone', summary: 'My groups and channels (after a `groups` event)', in: { 'have?': arr(str('room ids whose messages you already hold')) }, out: { groups: arr(ref('Group')), gMsgs: map(arr(ref('Message'))), profiles: ref('Profiles') }, example: { have: [] } },
  { name: 'group-join', tag: T.groups, who: 'member', summary: 'Join or ask to join a group', in: { id: str(), 'answers?': map(str(), 'question id → answer') }, out: { 'status?': oneOfStr(['member', 'requested']) }, example: { id: '<roomId>', answers: {} } },
  { name: 'group-answers', tag: T.groups, who: 'member', summary: 'Answer / change my answers to a group\'s questions', in: { id: str(), answers: map(str()) } },
  { name: 'group-leave', tag: T.groups, who: 'member', summary: 'Leave · cancel my request · decline an invite', in: { id: str() } },
  { name: 'room-info', tag: T.groups, who: 'anyone', summary: 'About a group: description, rules, members', in: { id: str() }, out: { id: str(), name: str(), description: str(), rules: str(), kind: oneOfStr(['group', 'channel']), join: oneOfStr(['open', 'request', 'invite']), createdAt: str('ISO date'), 'count?': int('how many members (a member of a closed group sees only the admins in members)'), 'contact?': bool('members can reach each other'), members: arr(obj({ uid: str(), role: oneOfStr(['owner', 'admin', 'member']), 'team?': bool() })), profiles: ref('Profiles') } },
  { name: 'join-link', tag: T.groups, who: 'member', summary: 'Join with an invite link\'s token', in: { token: str() }, out: { id: str(), name: str() } },
  { name: 'join-look', tag: T.groups, who: 'anyone', summary: 'What an invite link leads to, before joining', in: { token: str() }, out: { room: nul(obj({ id: str(), name: str(), description: str(), rules: str(), kind: oneOfStr(['group', 'channel']), photo: nul(str()), gradient: nul(str()), members: int('how many people, never who'), e2ee: bool(), joined: bool('I am in it already') })) }, notes: '`room: null`: the link doesn\'t work (reset, turned off, or the group is gone). Nothing is joined.' },
  // ---- groups, admins (§8.6)
  { name: 'room-create', tag: T.admin, who: 'member', summary: 'Create a group or channel', in: { ...roomFields, 'e2ee?': bool('end-to-end encrypted: only a private group (join request / invite, not public; no preview), ≤ 200 members, sealed messages only; chosen once') }, out: { id: str() }, example: { name: 'Gunners', description: 'Arsenal fans', rules: 'Be nice', kind: 'group', join: 'open', visibility: 'public', preview: true, forward: true } },
  { name: 'room-update', tag: T.admin, who: 'member', summary: 'Edit a room (send every field)', in: { id: str(), ...roomFields }, example: { id: '<roomId>', name: 'Gunners', description: 'Arsenal fans', rules: 'Be nice', kind: 'group', join: 'request', visibility: 'public', preview: true, forward: true } },
  { name: 'room-remove', tag: T.admin, who: 'member', summary: 'Archive or delete a room (owner / team)', in: { id: str(), mode: oneOfStr(['archive', 'delete']) } },
  { name: 'room-members', tag: T.admin, who: 'member', summary: 'Members, requests and invites (admins)', in: { id: str() }, out: { list: arr(ref('RoomMemberRow')), owner: nul(str()), profiles: ref('Profiles'), questions: arr(ref('Question')) } },
  { name: 'room-member', tag: T.admin, who: 'member', summary: 'invite · accept · decline · remove · admin · unadmin', in: { id: str(), uid: str(), action: oneOfStr(['invite', 'accept', 'decline', 'remove', 'admin', 'unadmin']) } },
  { name: 'room-invite', tag: T.admin, who: 'member', summary: 'Invite link: peek · get · reset · off', in: { id: str(), 'action?': oneOfStr(['peek', 'get', 'reset', 'off']) }, out: { token: nul(str()) }, example: { id: '<roomId>', action: 'get' } },
  { name: 'room-photo', tag: T.admin, who: 'member', summary: 'Room picture (or remove=1)', form: { id: { type: 'string', required: true }, file: { type: 'file' }, remove: { type: 'string', description: '1 to remove' } }, out: { photo: nul(str()) } },
  { name: 'room-color', tag: T.admin, who: 'member', summary: 'Room colours', in: { id: str(), gradient: str() } },
  // ---- notifications (§8.7)
  { name: 'push-subscribe', tag: T.push, who: 'signed-in', summary: 'Register this device for notifications', in: { 'native?': nativeDevice, 'sub?': webSub, 'locale?': str() }, example: { native: { kind: 'fcm', token: '<FCM registration token>', platform: 'android' }, locale: 'en' }, notes: 'Phone: `native`. Browser: `sub`. Which phone services work: `GET /chat-api/config` → `push.native`. Re-send on every app start and after sign-in.' },
  { name: 'push-unsubscribe', tag: T.push, who: 'anyone', summary: 'Forget this device (before logout)', in: { 'native?': obj({ kind: oneOfStr(NATIVE_PUSH_KINDS), token: str() }), 'endpoint?': str('browsers') }, example: { native: { kind: 'fcm', token: '<FCM registration token>' } } },
  { name: 'push-prefs', tag: T.push, who: 'signed-in', summary: 'Read / change: text on lock screen, muted groups', in: { 'preview?': bool(), 'mute?': obj({ room: str('g:<roomId>'), on: bool() }) }, out: { preview: bool(), muted: arr(str()) }, example: {} },
  // ---- stickers (§8.8)
  { name: 'stickers', tag: T.stickers, who: 'signed-in', summary: 'My personal stickers', in: {}, out: { stickers: arr(ref('MySticker')) } },
  { name: 'sticker', tag: T.stickers, who: 'signed-in', summary: 'Save a picture as a personal sticker', form: { file: { type: 'file', required: true, description: '≤ 5 MB' } }, out: { sticker: ref('MySticker') } },
  { name: 'sticker-remove', tag: T.stickers, who: 'signed-in', summary: 'Remove one of my stickers', in: { id: str() } },
  // ---- staff (§8.9)
  { name: 'thread', tag: T.staff, who: 'staff', summary: 'Load a member\'s help chat', in: { uid: str() }, out: { list: arr(ref('Message')), profiles: ref('Profiles') } },
  { name: 'mute', tag: T.staff, who: 'staff', summary: 'Mute / unmute a member', in: { uid: str(), on: bool() } },
]

const WHO: Record<Who, string> = { anyone: 'Anyone (also signed out).', member: 'Signed-in member.', 'signed-in': 'Signed in (member or team).', staff: 'Team accounts only.' }
const STATUS_TEXT: Record<number, string> = { 400: 'Refused (rules, bad input)', 401: 'Sign in first / wrong email or password', 403: 'Not allowed', 404: 'Gone, hidden or unknown', 409: 'Already used / already answered', 415: 'Body is not JSON', 429: 'Too fast / too many', 500: 'Server error', 503: 'Not set up on this server' }

const pascal = (s: string) => s.replace(/(^|-)(\w)/g, (_, __, c: string) => c.toUpperCase())
const camel = (s: string) => s.replace(/-(\w)/g, (_, c: string) => c.toUpperCase())
const json = (schema: unknown, example?: unknown) => ({ 'application/json': { schema, ...(example !== undefined ? { example } : {}) } })
const errorList = (errs: DocError[]) => errs.map((e) => `- \`${e.key}\`${e.text ? ` — ${e.text}` : ''}`).join('\n')

/** The error answers of one action: one entry per HTTP status, each listing the possible error keys (with their English text). */
function errorResponses(name: string, isForm: boolean, actionErrors: Record<string, DocError[]>) {
  const errs = [...(actionErrors[name] || []), ...COMMON_ERRORS.filter((e) => (isForm ? e.forms : e.json))]
  const byStatus = new Map<number, DocError[]>()
  for (const e of errs) byStatus.set(e.status, [...(byStatus.get(e.status) || []), e])
  return Object.fromEntries([...byStatus.entries()].sort(([a], [b]) => a - b).map(([status, list]) => [status, {
    description: `${STATUS_TEXT[status] || 'Refused'}. \`error\` is the translated text of one of:\n${errorList(list)}`,
    content: json(ref('Error')),
  }]))
}

/** `actionErrors`: normally the generated list; pnpm api:docs passes the one it just read from the code */
export function openapi(serverUrl: string, actionErrors: Record<string, DocError[]> = ACTION_ERRORS) {
  const schemas: Record<string, Schema> = { ...SCHEMAS, ...EVENTS }
  const paths: Record<string, unknown> = {}
  for (const a of ACTIONS) {
    const P = pascal(a.name)
    let body: unknown
    if (a.form) {
      const formSchema = { type: 'object', required: Object.entries(a.form).filter(([, f]) => f.required).map(([k]) => k), properties: Object.fromEntries(Object.entries(a.form).map(([k, f]) => [k, f.type === 'file' ? { type: 'string', format: 'binary', description: f.description } : { type: 'string', description: f.description }])) }
      if (RETRYABLE.has(a.name)) (formSchema.properties as Record<string, unknown>).opId = { type: 'string', description: OP_ID }
      schemas[P + 'Form'] = formSchema
      body = { required: true, content: { 'multipart/form-data': { schema: ref(P + 'Form') } } }
    } else {
      schemas[P + 'Input'] = obj({ ...(a.in || {}), ...(RETRYABLE.has(a.name) ? { 'opId?': str(OP_ID) } : {}) })
      body = { required: true, content: json(ref(P + 'Input'), a.example ?? exampleOf(a.in || {})) }
    }
    const okSchema = obj({ ok: { type: 'boolean', const: true }, ...(a.session ? SESSION_FIELDS : a.out || {}), ...(RETRYABLE.has(a.name) ? { 'replayed?': bool('this opId had already run: the first answer') } : {}) })
    schemas[P + 'Result'] = okSchema
    paths['/chat-api/' + a.name] = {
      post: {
        tags: [a.tag],
        summary: a.summary,
        operationId: camel(a.name),
        description: [WHO[a.who], a.notes || '', 'Details: docs/CHAT-MOBILE-API.md §8.'].filter(Boolean).join('\n\n'),
        ...(a.who === 'anyone' ? { security: [{}, { bearer: [] }] } : {}),
        parameters: [{ $ref: '#/components/parameters/locale' }, ...(a.app ? [{ $ref: '#/components/parameters/client' }] : [])],
        requestBody: body,
        responses: { 200: { description: 'Done', content: json(ref(P + 'Result'), a.returns ? { ok: true, ...a.returns } : undefined) }, ...errorResponses(a.name, !!a.form, actionErrors) },
      },
    }
  }
  paths['/chat-api/stream'] = {
    get: {
      tags: ['Live stream'], summary: 'The live feed (Server-Sent Events)', operationId: 'stream', security: [{}, { bearer: [] }],
      description: 'Keeps the connection open. Each event is a line `data: <StreamEvent JSON>` then a blank line; `: ping` every 20 s. First event `hello` (everything to draw the chat), then `msg`, `peersDelta`, `pm`, `groups`, `matches`, `receipt`… (schema **StreamEvent**, API §7). Swagger can\'t show a stream: try it with `curl -N -H "Authorization: Bearer <token>" <server>/chat-api/stream?locale=en`.',
      parameters: [{ name: 'locale', in: 'query', schema: { type: 'string', example: 'en' } }],
      responses: { 200: { description: 'text/event-stream of StreamEvent', content: { 'text/event-stream': { schema: ref('StreamEvent') } } } },
    },
  }
  schemas.Config = obj({
    ok: { type: 'boolean', const: true },
    locale: str('the language of this answer'), defaultLocale: str(), dir: oneOfStr(['ltr', 'rtl']),
    languages: arr(ref('Language')), siteName: str(), agentName: nul(str('name shown for the team in help chats')),
    'siteUrl?': nul(str('the public website (invite links: <siteUrl>/<lang>/chat/join-<token>); null when not set')),
    chat: ref('ChatSettings'), strings: map(str(), 'every UI text in this language (≈ 850 keys)'),
    stickers: arr(ref('TeamSticker')), wallpapers: arr(ref('Wallpaper')), 'gifs?': nul(obj({ key: str('for api.klipy.com, asked by the app itself (API §8.22)') }, 'null: no GIFs')), 'maps?': nul(obj({ url: str('a map picture: {z} zoom, {x}, {y} (and {r}: "@2x" on a sharp screen, else empty); loaded by the app itself (API §8.20)'), credit: str('always shown on the map'), zoom: int('the closest zoom there is') }, 'null: no maps')), 'translate?': nul(obj({ langs: arr(obj({ code: str(), name: str('in this language') }), 'what `translate` can translate into') }, 'null: this server translates nothing (API §8.23)')), matches: arr(ref('Match')),
    theme: map({ type: ['string', 'boolean'] }, 'the Navy chat theme in the colours of the back office: colour tokens (--g, --i, --mb… as #RRGGBB or #RRGGBBAA), dark, bubble, wallpaper'),
    push: ref('PushInfo'),
    'app?': obj({ minVersion: nul(str('e.g. 1.2.0: older apps must update first')), ios: nul(str('App Store page')), android: nul(str('Google Play page')) }, 'J12 update required'),
  }, 'Everything the app needs to draw the chat.')
  paths['/chat-api/config'] = {
    get: {
      tags: ['App configuration'], summary: 'Texts, settings, rules, stickers, wallpapers, theme, languages, notifications', operationId: 'config', security: [{}],
      description: 'Public, cached 60 s. Ask on app start and when the language changes; keep the last copy for offline starts (API §3.1).',
      parameters: [{ name: 'locale', in: 'query', schema: { type: 'string', example: 'en' } }],
      responses: { 200: { description: 'The configuration', content: json(ref('Config')) }, 404: { description: 'No language set up yet', content: json(ref('Error')) } },
    },
  }
  schemas.MatchList = obj({ items: arr(ref('Match')), total: int(), page: int(), pages: int(), more: bool(), choices: ref('MatchChoices') })
  schemas.MatchDetail = obj({ m: ref('Match'), details: nul(free('API-Football statistics, line-ups and events, as stored (fetched when the match is opened)')) })
  paths['/match-api/list'] = {
    get: {
      tags: ['Matches'], summary: 'A page of matches + filter choices', operationId: 'matchList', security: [{}],
      parameters: [
        { name: 'status', in: 'query', schema: { type: 'string', enum: ['ft', 'live', 'upcoming', 'all'], default: 'ft' } },
        { name: 'sport', in: 'query', schema: { type: 'string' } }, { name: 'country', in: 'query', schema: { type: 'string' } },
        { name: 'league', in: 'query', schema: { type: 'string' } }, { name: 'q', in: 'query', schema: { type: 'string' } },
        { name: 'page', in: 'query', schema: { type: 'integer', default: 1 } }, { name: 'limit', in: 'query', schema: { type: 'integer', default: 24 } },
      ],
      responses: { 200: { description: 'A page', content: json(ref('MatchList')) }, 503: { description: 'Match data unavailable', content: json(ref('Error')) } },
    },
  }
  paths['/match-api/detail'] = {
    get: {
      tags: ['Matches'], summary: 'One match with statistics, line-ups, timeline', operationId: 'matchDetail', security: [{}],
      parameters: [{ name: 'id', in: 'query', required: true, schema: { type: 'string' } }],
      responses: { 200: { description: 'The match', content: json(ref('MatchDetail')) }, 404: { description: 'Not found', content: json(ref('Error')) }, 503: { description: 'Match data unavailable', content: json(ref('Error')) } },
    },
  }
  for (const [p, summary] of [['site', 'One language\'s whole page (website)'], ['languages', 'Enabled languages'], ['brand', 'Site name, logo, colours'], ['room-card', 'What a public group / an invite link is: name, picture, words, size (invite page, link previews)']] as const) {
    paths['/site-api/' + p] = {
      get: {
        tags: ['Website data'], summary, operationId: 'site' + pascal(p), security: [{}],
        parameters: p === 'site' ? [{ name: 'locale', in: 'query', required: true, schema: { type: 'string', example: 'en' } }] : p === 'room-card' ? [{ name: 'slug', in: 'query', required: true, schema: { type: 'string', example: 'g-<roomId>' } }] : [],
        responses: { 200: { description: 'OK', content: json(free('Website data (not used by the app)')) } },
      },
    }
  }
  schemas.TeamLoginInput = obj({ email: str(), password: str() })
  schemas.TeamLoginResult = obj({ message: str(), token: str('JWT: send it as "Authorization: JWT <token>"'), exp: int('token expiry, seconds since 1970'), user: { type: 'object', additionalProperties: true, properties: { id: str(), email: str(), name: nul(str()), roles: arr(str()) }, required: ['id', 'email'], description: 'the team account' } })
  paths['/api/users/login'] = {
    post: {
      tags: [T.staff], summary: 'Sign in with a team account (back-office email and password)', operationId: 'teamLogin', security: [{}],
      description: 'Team accounts (the back office\'s users) sign in here, not with `login` (that one is for members). The token then works on every chat call and on the stream, with the team\'s rights (help chats, moderation). Payload\'s own endpoint: 5 wrong tries lock the account for 10 minutes.',
      requestBody: { required: true, content: json(ref('TeamLoginInput'), { email: 'team@talkbie.test', password: 'talkbie-test-1' }) },
      responses: { 200: { description: 'Signed in', content: json(ref('TeamLoginResult')) }, 401: { description: 'Wrong email or password', content: json(obj({ errors: arr(obj({ message: str() })) })) } },
    },
  }
  schemas.TestPushNote = obj({ at: int('ms'), token: str(), title: str(), body: str(), tag: str(), data: map(str()), 'msg?': obj({ who: str(), said: str(), reply: bool(), draws: bool(), 'expiresAt?': int('ms, when it disappears'), words: map(str()) }, 'chat messages: what the phone draws (Reply only when `reply`)') })
  paths['/docs/test-push'] = {
    get: {
      tags: ['Testing (development only)'], summary: 'Notifications "sent" to a test device', operationId: 'testPush', security: [{}],
      description: 'Only when the server runs with `PUSH_TEST=on` and not in production (else 404). Register a device with `push-subscribe { native: { kind: "test", token: "test-<anything>" } }`, make someone write to you, then read what the phone would have shown here (newest first, last 200).',
      parameters: [{ name: 'token', in: 'query', required: true, schema: { type: 'string', example: 'test-my-phone' } }],
      responses: { 200: { description: 'The notifications', content: json(obj({ notes: arr(ref('TestPushNote')) })) }, 404: { description: 'Test notifications are off' } },
    },
  }
  return {
    openapi: '3.1.0',
    info: {
      title: 'TalkBie API',
      version: '1.0',
      description: [
        'One API for the website and the mobile app.',
        '**Try it:** call `login` (it sends `x-oc-client: app`), copy `token` from the answer, click **Authorize** and paste it. Every signed-in call then sends `Authorization: Bearer <token>`.',
        '**Test accounts (development and staging only):** `pnpm seed:test` on the API server creates `ana@talkbie.test`, `ben@talkbie.test`, `cleo@talkbie.test` (members) and `team@talkbie.test` (team), all with the password `talkbie-test-1`. Ana and Ben already have a private chat. Sample matches come from `pnpm seed`; test notifications: `PUSH_TEST=on`, see **Testing**.',
        'Answers are `{ ok: true, … }` or `{ error: "<already translated>" }`. Language of the errors: header `x-oc-locale`. Each action lists its possible error keys under its error statuses.',
        '**Offline and retries:** the actions marked with `opId` run once per account and opId (kept 7 days). `hello.cursor` + **sync** give what changed while away.',
        'Full guide: docs/CHAT-MOBILE-API.md. This description as a file: GET /docs/openapi.json (Postman: docs/api/oddsclub.postman_collection.json).',
      ].join('\n\n'),
    },
    servers: [{ url: serverUrl }],
    security: [{ bearer: [] }],
    tags: [...new Set(['App configuration', 'Live stream', ...ACTIONS.map((a) => a.tag), 'Matches', 'Website data', 'Testing (development only)'])].map((name) => ({ name })),
    paths,
    components: {
      schemas,
      securitySchemes: { bearer: { type: 'http', scheme: 'bearer', bearerFormat: 'JWT', description: 'The `token` from login / signup / reset / refresh.' } },
      parameters: {
        locale: { name: 'x-oc-locale', in: 'header', schema: { type: 'string', default: 'en' }, description: 'Language of error messages' },
        client: { name: 'x-oc-client', in: 'header', schema: { type: 'string', default: 'app', enum: ['app'] }, description: 'Send `app` to receive the token in the answer' },
      },
    },
  }
}

/** a "Try it out" body when an action has no hand-written example: placeholders from the field names */
function exampleOf(fields: Record<string, Schema>) {
  const out: Record<string, unknown> = {}
  for (const [k, s] of Object.entries(fields)) {
    if (k.endsWith('?')) continue
    out[k] = s.type === 'boolean' ? true : s.type === 'integer' ? 0 : s.type === 'array' ? [] : Array.isArray(s.enum) ? s.enum[0] : s.type === 'object' ? {} : `<${k}>`
  }
  return out
}

/** Actions the server has that this file doesn't describe (should stay empty: checked by the docs route and pnpm api:check). */
export function undocumented(serverActions: string[]) {
  const known = new Set(ACTIONS.map((a) => a.name))
  return serverActions.filter((a) => !known.has(a))
}
