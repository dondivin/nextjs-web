/*
 * The API's description in OpenAPI 3.1, for the Swagger page (GET /docs), Postman / Bruno, and the mobile app's Dart client
 * (generated from it: pnpm api:docs). One entry per action below, kept in step with src/app/chat-api/[action]/route.ts:
 *  - an action the server has but this list lacks is caught by `undocumented` (checked by the docs route and by pnpm api:check);
 *  - shapes are defined once in ./schemas.ts and referenced here;
 *  - the errors of each action are read from the code (src/chat/service.ts) into ./errors.gen.ts by pnpm api:docs.
 * Full explanations (rules, limits, events) stay in docs/CHAT-MOBILE-API.md.
 */
import { arr, bool, EVENTS, free, int, map, nul, obj, oneOfStr, ref, REACTION_KEYS, NATIVE_PUSH_KINDS, SCHEMAS, SESSION_FIELDS, str, type Schema } from './schemas'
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

const T = { account: 'Account and sign-in', messages: 'Messages', presence: 'Presence and receipts', people: 'People and private chats', groups: 'Groups and channels', admin: 'Groups and channels (admins)', push: 'Notifications', stickers: 'Stickers', staff: 'Team (staff)' }

const roomTarget = { 'room?': str('lounge · a match id · g:<roomId>'), 'pmTo?': str('the other member\'s id (private chat)'), 'dmTo?': str('help chat: a member sends their own id, the team the member\'s id') }
const roomFields = {
  name: str('2–40 characters'), 'description?': str(), 'rules?': str(),
  'kind?': oneOfStr(['group', 'channel']), 'join?': oneOfStr(['open', 'request', 'invite']), 'visibility?': oneOfStr(['public', 'members', 'hidden']),
  'preview?': bool('non-members can read before joining'), 'forward?': bool('messages can be forwarded'),
  'gradient?': str('linear-gradient(135deg, #RRGGBB, #RRGGBB)'), 'questions?': arr(ref('QuestionInput')), 'bannedWords?': arr(str()),
}
const nativeDevice = obj({ kind: oneOfStr(NATIVE_PUSH_KINDS), token: str('device token from Firebase / Apple / Expo (test: "test-<anything>")'), 'platform?': oneOfStr(['ios', 'android']) })
const webSub = obj({ endpoint: str(), keys: obj({ p256dh: str(), auth: str() }) }, 'browsers only: the PushSubscription')

export const ACTIONS: Action[] = [
  // ---- account (API §8.1)
  { name: 'signup', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Create a member account and sign in', in: { name: str('2–24 characters, unique'), email: str(), password: str('8 or more characters'), 'gradient?': str('avatar colours; random when missing') }, example: { name: 'Ana', email: 'ana@example.com', password: 'password123', gradient: 'linear-gradient(135deg, #2F6FE0, #7CC242)' }, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 }, notes: 'Without `x-oc-client: app` only a cookie is set (website).' },
  { name: 'login', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Sign in with email and password', in: { email: str(), password: str() }, example: { email: 'ana@oddsclub.test', password: 'oddsclub-test-1' }, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 }, notes: '8 wrong tries → locked 10 minutes (429). Copy `token` into **Authorize** to try the signed-in actions.' },
  { name: 'refresh', tag: T.account, who: 'member', session: true, summary: 'New token for the same sign-in (30 more days)', in: {}, returns: { name: 'Ana', token: '<JWT>', exp: 1799688391 } },
  { name: 'logout', tag: T.account, who: 'anyone', summary: 'Sign out (ends the session on the server: the token stops working)', in: {}, notes: 'App: call push-unsubscribe first.' },
  { name: 'profile', tag: T.account, who: 'member', summary: 'Change my name / colours, or remove my photo', in: { 'name?': str(), 'gradient?': str(), 'removePhoto?': bool() }, example: { name: 'Ana B', gradient: 'linear-gradient(135deg, #2F6FE0, #7CC242)', removePhoto: false } },
  { name: 'avatar', tag: T.account, who: 'member', summary: 'Upload my profile photo', form: { file: { type: 'file', required: true, description: 'jpeg/png/webp/gif/heic/heif/avif ≤ 5 MB' } }, out: { avatarUrl: nul(str()) }, returns: { avatarUrl: '/api/media/file/…' } },
  { name: 'rules', tag: T.account, who: 'member', summary: 'Accept the house rules (needed before posting, reacting, requests, joining)', in: {} },
  { name: 'seen', tag: T.account, who: 'signed-in', summary: 'Update my "last seen"', in: {} },
  { name: 'delete-account', tag: T.account, who: 'member', summary: 'Delete my account for good', in: { confirm: oneOfStr(['DELETE'], 'the word, as a last check') }, example: { confirm: 'DELETE' }, notes: 'Signs out. Rooms I own pass to an admin (else the longest member; empty rooms are archived); requests, push sign-ups, stickers and receipts go; my messages stay as "Deleted account".' },
  { name: 'teams', tag: T.account, who: 'anyone', summary: 'Teams known from the matches (to pick the ones I follow)', in: { 'q?': str('part of a name') }, out: { teams: arr(ref('Team')) }, example: { q: 'harb' } },
  { name: 'my-teams', tag: T.account, who: 'member', summary: 'Replace the teams I follow (≤ 30)', in: { teams: arr(str('team name')) }, out: { teams: arr(str()) }, example: { teams: ['Harbour City'] }, notes: '`hello.me.teams` carries them.' },
  { name: 'predict', tag: T.messages, who: 'member', summary: 'Predict who wins a match (until kick-off; change it any time before)', in: { match: str('match id'), pick: oneOfStr(['home', 'draw', 'away']) }, out: { match: ref('PredictionMatch') }, example: { match: '<matchId>', pick: 'home' }, notes: '+10 points when right, settled once the match is over.' },
  { name: 'predictions', tag: T.messages, who: 'anyone', summary: "A match's poll, and/or my record", in: { 'match?': str('match id'), 'me?': bool('members: my points, streak and last 20') }, out: { 'match?': ref('PredictionMatch'), 'me?': ref('PredictionRecord') }, example: { match: '<matchId>', me: true } },
  { name: 'chat-folders', tag: T.account, who: 'member', summary: 'Replace my chat folders (≤ 10)', in: { folders: arr(obj({ id: str('a-z 0-9, ≤ 12'), name: str('≤ 24'), rooms: arr(str('app conversation id')) })) }, out: { folders: arr(ref('Folder')) }, example: { folders: [{ id: 'away', name: 'Away days', rooms: ['g:<roomId>', 'pm:<memberId>'] }] }, notes: 'The whole list each time (create · rename · delete · move a chat). `hello.me.folders` carries it.' },
  { name: 'chat-prefs', tag: T.account, who: 'member', summary: 'Pin a chat to the top (≤ 5) or archive it', in: { room: str('app conversation id: lounge · support · <matchId> · g:<id> · pm:<memberId>'), 'pin?': bool(), 'archive?': bool() }, out: { pinned: arr(str()), archived: arr(str()) }, example: { room: 'g:<roomId>', pin: true }, notes: 'Kept on the account (every phone); `hello.me` carries both lists. Pinning takes a chat out of the archive and the other way round.' },
  { name: 'pm-policy', tag: T.account, who: 'member', summary: 'Who may start a private chat with me', in: { policy: oneOfStr(['request', 'everyone', 'nobody']) }, out: { policy: oneOfStr(['request', 'everyone', 'nobody']) }, example: { policy: 'request' } },
  { name: 'forgot', tag: T.account, who: 'anyone', summary: 'Ask the team to approve a password reset', in: { email: str(), 'note?': str('for the team, ≤ 500') }, out: { id: str(), token: str('secret: keep it on the device') }, example: { email: 'ana@oddsclub.test', note: 'I changed phone' }, notes: 'Keep `{id, token}` on the device: only it can finish. 3 a day per email.' },
  { name: 'reset-status', tag: T.account, who: 'anyone', summary: 'How a reset request is going', in: { id: str(), token: str() }, out: { status: oneOfStr(['pending', 'approved', 'denied', 'done', 'expired']), email: str() }, example: { id: '<id>', token: '<secret>' } },
  { name: 'reset', tag: T.account, who: 'anyone', app: true, session: true, summary: 'Set the new password after approval (signs in)', in: { id: str(), token: str(), password: str('8 or more') }, example: { id: '<id>', token: '<secret>', password: 'newpassword1' } },
  // ---- messages (§8.2)
  { name: 'send', tag: T.messages, who: 'signed-in', summary: 'Send a text message', in: { text: str(), ...roomTarget, 'reply?': obj({ id: str() }), 'clientId?': str('your optimistic id, echoed in the `msg` event') }, out: { id: str('message id') }, example: { text: 'Hello 👋', room: 'lounge', clientId: 'c-123' }, notes: 'Target: one of `room` · `pmTo` · `dmTo` (API §4).' },
  { name: 'image', tag: T.messages, who: 'signed-in', summary: 'Send a picture', form: { file: { type: 'file', required: true, description: '≤ 10 MB' }, text: { type: 'string', description: 'caption' }, room: { type: 'string', description: 'or pmTo / dmTo' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, reply: { type: 'string', description: 'JSON: {"id":"…"}' }, batch: { type: 'string', description: 'album id, same for photos sent together' } }, out: { id: str() } },
  { name: 'voice', tag: T.messages, who: 'signed-in', summary: 'Send a voice message', form: { file: { type: 'file', required: true, description: 'webm/ogg/mp4/m4a/aac/mpeg ≤ 4 MB' }, duration: { type: 'string', required: true, description: 'seconds' }, peaks: { type: 'string', description: 'JSON array of 0–100, ≤ 64 values' }, room: { type: 'string' }, pmTo: { type: 'string' }, dmTo: { type: 'string' }, clientId: { type: 'string' }, reply: { type: 'string' } }, out: { id: str() } },
  { name: 'sticker-send', tag: T.messages, who: 'signed-in', summary: 'Send a sticker on its own', in: { url: str('as `config.stickers` (the team\'s) or `stickers` (mine) give it'), ...roomTarget, 'reply?': obj({ id: str() }), 'clientId?': str() }, out: { id: str('message id') }, example: { url: '/api/media/file/goal.webp', room: 'lounge', clientId: 'c-124' }, notes: 'Same rules as `send`. Other addresses are refused.' },
  { name: 'react', tag: T.messages, who: 'member', summary: 'React to a message (one per person)', in: { id: str(), key: oneOfStr(REACTION_KEYS), on: bool() }, example: { id: '<messageId>', key: 'goal', on: true } },
  { name: 'edit', tag: T.messages, who: 'signed-in', summary: 'Change the text of my message (within 48 hours)', in: { id: str(), text: str('the new text; same rules as `send`') }, out: { edited: nul(int('ms: when; null when nothing changed')) }, example: { id: '<messageId>', text: 'Row F, gate 3' }, notes: 'Not forwarded copies or match events. Everyone gets the message again as a `msg` event with `edited`.' },
  { name: 'remove', tag: T.messages, who: 'signed-in', summary: 'Delete my message (staff: any)', in: { id: str() } },
  { name: 'report', tag: T.messages, who: 'member', summary: 'Report a message', in: { id: str(), 'reason?': oneOfStr(['selling', 'abuse', 'spam', 'scam', 'promo', 'other'], 'default other'), 'note?': str('a line for the team, ≤ 140') }, example: { id: '<messageId>', reason: 'selling' }, notes: 'The author never learns who reported it. A second report of the same message by the same member is ignored.' },
  { name: 'forward', tag: T.messages, who: 'signed-in', summary: 'Forward a message to up to 5 chats', in: { id: str(), to: arr(str('app conversation id'), undefined, { maxItems: 5 }) }, out: { sent: int(), failed: arr(obj({ to: str(), error: str() })) }, example: { id: '<messageId>', to: ['lounge', 'g:<roomId>'] } },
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
  { name: 'room-info', tag: T.groups, who: 'anyone', summary: 'About a group: description, rules, members', in: { id: str() }, out: { id: str(), name: str(), description: str(), rules: str(), kind: oneOfStr(['group', 'channel']), join: oneOfStr(['open', 'request', 'invite']), createdAt: str('ISO date'), members: arr(obj({ uid: str(), role: oneOfStr(['owner', 'admin', 'member']), 'team?': bool() })), profiles: ref('Profiles') } },
  { name: 'join-link', tag: T.groups, who: 'member', summary: 'Join with an invite link\'s token', in: { token: str() }, out: { id: str(), name: str() } },
  // ---- groups, admins (§8.6)
  { name: 'room-create', tag: T.admin, who: 'member', summary: 'Create a group or channel', in: roomFields, out: { id: str() }, example: { name: 'Gunners', description: 'Arsenal fans', rules: 'Be nice', kind: 'group', join: 'open', visibility: 'public', preview: true, forward: true } },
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
      schemas[P + 'Form'] = formSchema
      body = { required: true, content: { 'multipart/form-data': { schema: ref(P + 'Form') } } }
    } else {
      schemas[P + 'Input'] = obj(a.in || {})
      body = { required: true, content: json(ref(P + 'Input'), a.example ?? exampleOf(a.in || {})) }
    }
    const okSchema = obj({ ok: { type: 'boolean', const: true }, ...(a.session ? SESSION_FIELDS : a.out || {}) })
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
    stickers: arr(ref('TeamSticker')), wallpapers: arr(ref('Wallpaper')), matches: arr(ref('Match')),
    theme: map({ type: ['string', 'number', 'boolean'] }, 'the OddsClub chat theme set in the back office (field → value)'),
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
  for (const [p, summary] of [['site', 'One language\'s whole page (website)'], ['languages', 'Enabled languages'], ['brand', 'Site name, logo, colours'], ['room-card', 'Link-preview card of a public group / invite link']] as const) {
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
      requestBody: { required: true, content: json(ref('TeamLoginInput'), { email: 'team@oddsclub.test', password: 'oddsclub-test-1' }) },
      responses: { 200: { description: 'Signed in', content: json(ref('TeamLoginResult')) }, 401: { description: 'Wrong email or password', content: json(obj({ errors: arr(obj({ message: str() })) })) } },
    },
  }
  schemas.TestPushNote = obj({ at: int('ms'), token: str(), title: str(), body: str(), tag: str(), data: map(str()) })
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
      title: 'OddsClub API',
      version: '1.0',
      description: [
        'One API for the website and the mobile app.',
        '**Try it:** call `login` (it sends `x-oc-client: app`), copy `token` from the answer, click **Authorize** and paste it. Every signed-in call then sends `Authorization: Bearer <token>`.',
        '**Test accounts (development and staging only):** `pnpm seed:test` on the API server creates `ana@oddsclub.test`, `ben@oddsclub.test`, `cleo@oddsclub.test` (members) and `team@oddsclub.test` (team), all with the password `oddsclub-test-1`. Ana and Ben already have a private chat. Sample matches come from `pnpm seed`; test notifications: `PUSH_TEST=on`, see **Testing**.',
        'Answers are `{ ok: true, … }` or `{ error: "<already translated>" }`. Language of the errors: header `x-oc-locale`. Each action lists its possible error keys under its error statuses.',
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
