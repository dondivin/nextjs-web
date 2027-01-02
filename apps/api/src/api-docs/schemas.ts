/*
 * The API's data shapes as JSON Schema (OpenAPI 3.1 components), defined ONCE and referenced by every action and event.
 * They describe what the server really sends (src/chat/data.ts WireMsg / Profile, src/chat/groups.ts GroupView,
 * src/chat/pm.ts PmRel, src/chat/hub.ts Peer, src/chat/service.ts snapshot(), src/app/chat-api/config/route.ts,
 * src/app/match-api/[action]/route.ts). Changing one of those means changing it here: the Dart client of the mobile app
 * is generated from these (pnpm api:docs), and `pnpm api:check` reports a change that would break it.
 *
 * Small helper language: obj({ name: str(), 'note?': str() }) → `note` optional, every other key required.
 */

export type Schema = Record<string, unknown>

export const ref = (name: string): Schema => ({ $ref: `#/components/schemas/${name}` })
export const str = (description?: string, extra: Schema = {}): Schema => ({ type: 'string', ...(description ? { description } : {}), ...extra })
export const int = (description?: string, extra: Schema = {}): Schema => ({ type: 'integer', ...(description ? { description } : {}), ...extra })
export const num = (description?: string): Schema => ({ type: 'number', ...(description ? { description } : {}) })
export const bool = (description?: string): Schema => ({ type: 'boolean', ...(description ? { description } : {}) })
export const arr = (items: Schema, description?: string, extra: Schema = {}): Schema => ({ type: 'array', items, ...(description ? { description } : {}), ...extra })
export const map = (values: Schema, description?: string): Schema => ({ type: 'object', additionalProperties: values, ...(description ? { description } : {}) })
export const oneOfStr = (values: string[], description?: string): Schema => ({ type: 'string', enum: values, ...(description ? { description } : {}) })
/** a value that may also be null (primitives: type list; refs/objects: anyOf) */
export const nul = (s: Schema): Schema => (typeof s.type === 'string' ? { ...s, type: [s.type, 'null'] } : { anyOf: [s, { type: 'null' }] })
/** `next: devices` (auth-verify, auth-password): the choice to offer */
export const bothOut = (): Record<string, Schema> => ({ 'device?': obj({ name: str(), platform: nul(str()) }, 'the main phone signed in now (`next: devices`)'), 'both?': bool('false: too many linked devices, only "use this one" is left'), 'max?': int('linked devices allowed') })
/** any JSON value the server does not describe further */
export const free = (description: string): Schema => ({ type: 'object', additionalProperties: true, description })

export function obj(props: Record<string, Schema>, description?: string): Schema {
  const properties: Record<string, Schema> = {}
  const required: string[] = []
  for (const [k, v] of Object.entries(props)) {
    const optional = k.endsWith('?')
    const name = optional ? k.slice(0, -1) : k
    properties[name] = v
    if (!optional) required.push(name)
  }
  return { type: 'object', properties, ...(required.length ? { required } : {}), ...(description ? { description } : {}) }
}

const id = (what = 'id') => str(`${what} (MongoDB ObjectId, 24 hex characters)`)
export const ms = (what: string) => int(`${what} (milliseconds since 1970)`)
const gradient = () => str('CSS gradient "linear-gradient(135deg, #RRGGBB, #RRGGBB)"', { pattern: '^linear-gradient\\(\\d{1,3}deg, #[0-9a-fA-F]{6}, #[0-9a-fA-F]{6}\\)$' })
const url = (what: string) => str(`${what}: a full URL, or a path starting with "/" (prefix the API base URL)`)

/** what login / signup / reset / refresh answer (besides ok) */
export const SESSION_FIELDS: Record<string, Schema> = {
  name: str('my display name'),
  token: str('JWT: send it as "Authorization: JWT <token>" (only when the call sent x-oc-client: app)'),
  exp: nul(int('token expiry, seconds since 1970')),
}

export const NATIVE_PUSH_KINDS = ['expo', 'fcm', 'apns', 'test']

/** Every shared shape. Order = order in Swagger's "Schemas" list. */
export const SCHEMAS: Record<string, Schema> = {
  Error: obj({ error: str('Already translated (header x-oc-locale): show it as is, e.g. in a toast.') }, 'Any refused call (HTTP status ≠ 200).'),

  // ---- messages
  ChatImage: obj({ url: url('The picture'), w: int('width in pixels'), h: int('height in pixels'), 'thumb?': str('tiny preview, data:image/webp;base64 (~1 KB)'), 'size?': int('bytes') }),
  VoiceInfo: obj({ url: url('The audio file'), dur: num('length in seconds'), peaks: arr(int(undefined, { minimum: 0, maximum: 100 }), 'waveform bars 0–100 (≤ 64)'), 'size?': int('bytes') }),
  ReplyRef: obj({ id: id('the quoted message'), by: nul(str('its author id; null = system')), text: str(), 'kind?': oneOfStr(['photo', 'voice', 'video', 'doc']), 'thumb?': str(), 'dur?': num() }, 'The message this one answers.'),
  MatchEvent: obj({
    k: oneOfStr(['goal', 'own', 'pen', 'yellow', 'red', 'red2'], 'goal · own goal · penalty · yellow · red · second yellow'),
    min: int('minute'), 'x?': nul(int('added time')), side: oneOfStr(['home', 'away']), team: str(),
    'player?': nul(str()), 'assist?': nul(str()),
    'score?': nul(arr(int(), 'score right after a goal [home, away]', { minItems: 2, maxItems: 2 })),
    'off?': bool('goal taken back (VAR)'), key: str('unique key of the event'),
  }, 'A goal or a card in a match room (no author, no text).'),
  Message: obj({
    id: id('message id'),
    by: nul(str('author id (member or team account); null = system (match event)')),
    text: str('"" for a picture / voice message without caption'),
    ts: ms('when it reached the server; never changes (order, unread, receipts, edit limit)'),
    'sentAt?': ms('when its author wrote it, on their phone: shown to the author instead of `ts` (it may have waited for the network); never changes'),
    room: str('STORED conversation id (lounge, a match id, g:<id>, pm:<a>:<b>, dm:<memberId>): convert to the app id, API §4'),
    reply: nul(ref('ReplyRef')),
    reactions: map(map(bool()), 'reaction (love · like · laugh · wow · sad · pray · fire · clap · goal, or the emoji itself for any other) → { memberId: true }'),
    'image?': ref('ChatImage'), 'voice?': ref('VoiceInfo'),
    'video?': obj({ url: url('Video file'), dur: num('seconds (≤ 120)'), w: int(), h: int(), 'thumb?': str('tiny blurred first frame (data URL)'), 'size?': int('bytes'), 'sha256?': str('of the file (hex): check after download') }, 'a video'),
    'doc?': obj({ url: url('Document file'), name: str('file name to show'), mime: str('its type, e.g. application/pdf'), 'size?': int('bytes'), 'sha256?': str('of the file (hex)') }, 'a document (PDF, office, text…): show a file card'),
    'preview?': obj({ url: str('the link'), 'title?': str(), 'desc?': str(), 'site?': str('site name'), 'image?': str('its picture (WebP data URL, ≤ 40 KB): inside the message, so nobody loads the page again'), 'w?': int('width of the picture in pixels'), 'h?': int('height of the picture') }, 'preview of the first link in the text (fetched once by the server, for the sender)'),
    'expired?': oneOfStr(['photo', 'voice', 'video', 'doc'], 'the file was removed by the media clean-up: show "Photo expired"'),
    'locked?': obj({ kind: oneOfStr(['photo', 'voice', 'video', 'doc']), why: oneOfStr(['signin', 'group', 'team', 'none']) }, 'this viewer may not see the file'),
    'nosave?': bool('saving turned off in this room'),
    'mod?': bool('written by the team: show a team badge'),
    'deleted?': bool('only in a `msg` event: remove it from the list'),
    'clientId?': str('echo of the sender\'s optimistic id'),
    'fwd?': bool('a forwarded copy: show "Forwarded"'),
    'sticker?': str('a sticker sent on its own: draw this picture (about 140 px), no bubble'),
    'pin?': ms('pinned at the top of its chat, since when: show it in the bar under the chat\'s header (newest pin first)'),
    'edited?': ms('its text was changed by the author (when): show "edited"'),
    'up?': ms('last change of this message, any field: when two copies meet (stream, sync, history, the phone), keep the one with the highest `up`'),
    'lr?': obj({ by: str(), k: str(), at: ms('when') }, 'latest reaction (chat list preview)'),
    'ev?': ref('MatchEvent'),
    'cipher?': ref('Cipher'),
    'file?': obj({ url: url('Encrypted file'), 'size?': int('bytes'), 'kind?': oneOfStr(['image', 'voice', 'video', 'doc']), 'sha256?': str('of the encrypted bytes (hex): check after download') }, 'its encrypted attachment: download, then open it with the key inside the sealed message'),
    'exp?': ms('disappearing message: when it goes. Drop it at that moment, also offline (the server erases it and sends `deleted`)'),
    'once?': obj({ by: arr(str(), 'member ids who opened it'), 'over?': bool('its file is gone: opened by everyone, or 14 days old') }, 'a view-once photo (sealed): show a "View photo" line, never the picture; open it with `once-open`'),
    'poll?': obj({ 'options?': arr(str(), 'the answers; absent in an encrypted chat (inside the sealed message)'), 'multi?': bool('several answers allowed'), votes: map(str(), 'member id → what they chose: "1" or "0,2" (0 = the first answer); in an encrypted chat a sealed vote, API §8.12') }, 'a poll: `text` is the question. Vote with `poll-vote`'),
    'loc?': ref('Place'),
    'contact?': obj({ uid: str('member id') }, 'someone on TalkBie, sent as a card: show their picture and name (`profiles`), a tap opens their page. `text` is their name, for older apps'),
    'gif?': ref('Gif'),
    'invite?': obj({ id: str('the group or channel'), name: str('as it was then'), kind: oneOfStr(['group', 'channel']), 'gradient?': gradient() }, 'an invitation, written by the server for who is invited (also in an encrypted chat): a card with Join. Whether it still works: the room in `groups` has status `invited`. `text` is for older apps'),
    'story?': obj({ id: str('story id'), 'kind?': oneOfStr(['photo', 'video', 'text']), 'thumb?': url('Story picture'), 'sealed?': bool('an encrypted story: no picture here, show it from the phone\'s copy') }, 'an answer to a story: show the story above the text'),
    'call?': obj({ id: str('call id'), kind: oneOfStr(['voice', 'video']), status: oneOfStr(['ended', 'missed', 'declined', 'cancelled', 'busy', 'failed']), 'duration?': int('seconds') }, 'a call between the two people of this private chat: draw "Voice call · 3:12", "Missed video call"… (`by` is the caller)'),
    'note?': obj({ k: oneOfStr(['timer', 'call']), s: int('timer: 86400 · 604800 · 7776000, 0 = off; call: seconds talked, 0 while it is on or when nobody came'), 'id?': str('call: its id (gcall-join)'), 'kind?': oneOfStr(['voice', 'video'], 'call'), 'live?': bool('call: it is on now: offer to join'), 'n?': int('call that ended: how many took part') }, 'not a message: a line about the chat ("Ana turned on disappearing messages"; `by` did it). Draw it in the middle, no bubble; it is not unread. `text` is a fallback'),
    'sys?': obj({ k: oneOfStr(['created', 'name', 'photo', 'about', 'joined', 'link', 'invited', 'left', 'accepted', 'added', 'removed', 'admin']), 'uid?': str('the other person: who invited (`invited`), or who was accepted, added, removed or made admin'), 'what?': str('name: the new one'), 'off?': bool('photo: taken away; admin: no longer') }, 'not a message: a line a group or channel writes about itself ("Ana joined, invited by Ben"). `by` did it. Word it from this; `text` is for older apps. Lines about people only reach members, and only admins (and that person) where members can\'t see each other; `admin` only that person'),
  }, 'A message as the app receives it (stream `msg` and `hello`, `history`, `groups`, `thread`).'),

  // ---- people
  RoleBadge: obj({ label: str(), color: str('#RRGGBB') }),
  Profile: obj({
    name: str(), 'username?': str('@username without the @ (lowercase)'), 'about?': str('About: a short line (≤ 140)'), 'color?': str('name colour #RRGGBB'), 'gradient?': gradient(), 'avatarUrl?': url('Profile photo'),
    'staff?': bool('the team'), 'badge?': ref('RoleBadge'),
    'pm?': oneOfStr(['everyone', 'nobody'], 'who may start a private chat with them (absent = ask first)'),
  }),
  Profiles: map(ref('Profile'), 'person id → profile (everyone referenced by the answer)'),
  Person: obj({ uid: id('member id'), name: str(), 'username?': str(), 'about?': str(), 'color?': str(), 'gradient?': gradient(), 'avatarUrl?': url('Profile photo'), 'staff?': bool(), 'badge?': ref('RoleBadge'), 'pm?': oneOfStr(['everyone', 'nobody']) }, 'A search result: the profile plus its id.'),
  PmRel: obj({
    uid: id('the other member'),
    status: oneOfStr(['none', 'pending-out', 'pending-in', 'accepted', 'blocked']),
    'id?': str('request id'), 'note?': str('the note sent with the request'), 'at?': ms('requested at'), 'lastSeen?': ms('their last seen'), 'timer?': int('disappearing messages: new ones go after this many seconds (absent = off)'),
  }, 'My relation with another member (private chats).'),
  Me: obj({ name: str(), email: nul(str()), 'pmPolicy?': oneOfStr(['request', 'everyone', 'nobody'], 'members only'), 'seen?': oneOfStr(['everyone', 'contacts', 'nobody'], 'members: who sees when I am online or was last here'), 'readReceipts?': bool('members: read receipts in private chats'), 'pinned?': arr(str(), 'members: chats pinned to the top (app ids, newest pin first)'), 'archived?': arr(str(), 'members: archived chats (app ids)'), 'folders?': arr(ref('Folder'), 'members: my chat folders'), 'teams?': arr(str(), 'members: the teams I follow') }),
  Team: obj({ name: str(), logo: nul(str('image address')), sport: str() }, 'A team known from the matches (J1).'),
  Gif: obj({ url: str('its file at KLIPY (https://static*.klipy.com/…, animated WebP): load it from there, never copy it'), w: int(), h: int(), 'title?': str('what it shows, for screen readers') }, 'a GIF of KLIPY (API §8.22). The message\'s `text` is "GIF", for older apps'),
  Place: obj({ lat: num(), lng: num(), 'acc?': int('metres around it'), 'name?': str('street or place, ≤ 100') }, 'a place, as it was at that moment (never live): a tap opens the phone\'s maps. The message\'s `text` is its name and a map link, for older apps'),
  PredictionMatch: obj({ id: str('match id'), open: bool('voting until kick-off'), home: int('votes'), draw: int('votes'), away: int('votes'), total: int(), mine: nul(oneOfStr(['home', 'draw', 'away'])), result: nul(oneOfStr(['waiting', 'right', 'wrong', 'void'])), winner: nul(oneOfStr(['home', 'draw', 'away'], 'once the match is over')) }, 'A match poll as I see it (I2).'),
  PredictionRecord: obj({ points: int(), right: int(), settled: int(), streak: int('right in a row, newest first'), best: int('best run'), recent: arr(obj({ match: str(), home: str(), away: str(), startsAt: nul(str()), pick: oneOfStr(['home', 'draw', 'away']), result: oneOfStr(['waiting', 'right', 'wrong', 'void']), points: int() })) }, 'My predictions (I2).'),
  Folder: obj({ id: str(), name: str(), rooms: arr(str('app conversation id')) }, 'A chat folder (I6).'),
  Perms: obj({
    roleId: nul(str()), role: str('role name'), color: str('#RRGGBB'),
    createGroups: bool(), createChannels: bool(), maxRooms: int(), sendPictures: bool(), privateChats: bool(), showBadge: bool(),
  }, 'My rights (API §5.2).'),
  Agent: nul(obj({ uid: str(), lastSeen: ms('last seen'), profile: ref('Profile') }, 'The team member members see in their help chat.')),
  ThreadInfo: obj({ lastTs: ms('last message'), lastText: str(), lastBy: nul(str()), lastSeen: ms('member last seen'), 'photo?': bool(), 'voice?': bool() }, 'Team only: one help chat in the list.'),

  // ---- groups
  Question: obj({
    id: str('4–12 letters / digits'), text: str(), kind: oneOfStr(['choice', 'text']), options: arr(str()), required: bool(),
    badge: oneOfStr(['none', 'admins', 'everyone'], 'who sees the answer as a badge'),
  }, 'Asked when joining a group.'),
  QuestionInput: obj({
    'id?': str('keep the id to keep the answers'), text: str('2 characters or more'), 'kind?': oneOfStr(['choice', 'text']),
    'options?': arr(str(), 'choice: 2 or more, all different'), 'required?': bool(), 'badge?': oneOfStr(['none', 'admins', 'everyone']),
  }),
  RoomMedia: obj({ view: oneOfStr(['everyone', 'members', 'team', 'none'], 'who sees pictures and voice messages'), save: bool('saving allowed') }),
  Group: obj({
    id: id('room id'), name: str(), description: str(), rules: str(),
    kind: oneOfStr(['group', 'channel']), join: oneOfStr(['open', 'request', 'invite']),
    gradient: nul(gradient()), photo: nul(url('Room picture')),
    members: int('member count'), 'requests?': int('pending requests (admins only)'),
    status: oneOfStr(['member', 'requested', 'invited', 'none']),
    canRead: bool(), canPost: bool(), isAdmin: bool(), isOwner: bool(), owned: bool('made by a member (not the team)'),
    media: ref('RoomMedia'),
    vis: oneOfStr(['public', 'members', 'hidden']), preview: bool('non-members can read before joining'),
    forward: bool('its messages can be forwarded'),
    'timer?': int('disappearing messages: new ones go after this many seconds (absent = off)'),
    'contact?': bool('members can open each other\'s profile and message each other from the group (on in a new group)'),
    'post?': oneOfStr(['everyone', 'admins'], 'who writes (a channel: its admins)'), 'links?': oneOfStr(['everyone', 'admins'], 'who can send web links (a channel: its admins)'),
    questions: arr(ref('Question')), answered: bool('false only for a member who still has to answer the required questions'),
    'myAnswers?': map(str(), 'question id → my answer'),
    'invitedBy?': str('status `invited`: who invites me'),
    'badges?': map(arr(str()), 'member id → badges this viewer sees'),
    'bannedWords?': arr(str(), 'admins only'),
    'e2ee?': bool('end-to-end encrypted: send only sealed messages (`send` with `cipher`)'),
    'since?': ms('encrypted group I am in: when I joined. Nobody sealed the messages from before for me: leave out those the phone can\'t open'),
  }, 'A group or channel as this viewer sees it.'),
  Cipher: obj({ v: { type: 'integer', const: 1 }, t: oneOfStr(['pre', 'msg', 'skm'], 'pre = first message of a session (PreKey), msg = later ones, skm = a group message (Sender Key)'), b: str('the sealed bytes, base64 (≤ 96 KB)'), 'd?': str('sender\'s device id (set by the server)'), 'n?': int('sender\'s device number (set by the server; none: 1)'), 'to?': { type: 'object', additionalProperties: ref('CipherCopy'), description: '"<uid>.<n>" → the copy for that device: the other person\'s linked devices and my own others. `b` is for the other person\'s main phone. Send it, even empty, to say this app knows linked devices (409 when a device is missing: ask `keys-devices` again). Not in groups (one sender key per device).' } }, 'An end-to-end encrypted message: only the phones can open it. `text` is then "".'),
  CipherCopy: obj({ t: oneOfStr(['pre', 'msg']), b: str('sealed for one device, base64') }),
  Device: obj({ id: str('device id (made by the app)'), name: str(), platform: nul(oneOfStr(['ios', 'android', 'web'])), app: nul(str('app version')), signedInAt: nul(ms('')), lastSeenAt: nul(ms('')), signedOutAt: nul(ms('')), endReason: nul(oneOfStr(['signout', 'replaced', 'team', 'removed', 'main'], 'removed = signed out from the main phone; main = the main phone signed out')), active: bool('signed in now'), 'main?': bool('the main phone') }),
  OtherDevice: obj({ id: str(), name: str(), platform: nul(oneOfStr(['ios', 'android', 'web'])), app: nul(str()), signedInAt: nul(ms('')), lastSeenAt: nul(ms('')), n: int('its number: 1 = the main phone'), waiting: bool('linked, not approved yet'), identityKey: nul(str('base64: to work out the 30 digits and sign it')) }, 'Another device signed in to my account.'),
  DeviceInput: obj({ id: str('8–64 of A-Z a-z 0-9 _ -, made once when the app is installed and kept'), name: str('e.g. "Pixel 8", "iPhone 15", "Chrome on Windows"'), platform: oneOfStr(['ios', 'android', 'web']), 'app?': str('app version'), 'link?': bool('this app can be used next to the phone already signed in (`next: devices`)'), 'key?': str('the public key of this device (a P-256 point, 65 bytes: 04 · x · y, base64url). Made on the phone, the private half never leaves it. With it the phone gets new tokens by `session-renew`, no code.') }),
  AuthStep: obj({ next: oneOfStr(['done', 'password', 'name', 'devices'], 'devices = both or only this one (auth-devices) · done = signed in (token below) · password = ask the two-step password (auth-password) · name = new account, ask a username (auth-name)'), 'hint?': nul(str('two-step password hint')), 'resetAt?': nul(ms('a forgotten two-step password will be removed then')), 'token?': str('signed in (app only: send x-oc-client: app)'), 'exp?': int('token expiry, seconds since 1970'), 'name?': str('my username'), 'isNew?': bool('the account was just made'), ...bothOut(), 'linked?': bool('linked to the main phone') }, 'Where the sign-in is.'),
  KeyBundle: obj({ uid: str(), 'n?': int('device number (none: 1)'), 'linkSig?': str('n > 1: the main phone\'s signature of this identity (device-approve): check it, or don\'t use the bundle'), deviceId: str(), registrationId: int(), identityKey: str('base64'), signedPreKey: obj({ keyId: int(), publicKey: str(), signature: str() }), preKey: nul(obj({ keyId: int(), publicKey: str() }, 'one-time pre-key (used up; null when none left)')), changedAt: nul(ms('identity last changed')) }, 'What is needed to start an encrypted session with a member (X3DH).'),
  InboxItem: obj({ id: str(), from: str('member id'), 'n?': int('which device of theirs (none: 1)'), kind: oneOfStr(['senderkey', 'session', 'story', 'own', 'other']), room: nul(str('g:<id> for a sender key, story:<id> for a story key')), body: str('sealed, base64'), at: ms('') }),
  StoryItem: obj({ id: str(), kind: oneOfStr(['photo', 'video', 'text']), url: nul(url('Story file')), thumb: nul(url('Video thumbnail')), text: str('caption, or the text of a text story'), gradient: nul(gradient()), font: nul(oneOfStr(['sans', 'condensed', 'plex'], 'text story font')), overlay: nul(url('Video: transparent picture shown over it (drawings, text, stickers)')), duration: nul(int('seconds (videos)')), at: ms(''), expiresAt: ms(''), replies: bool('answers allowed'), seen: bool('I watched it'), reaction: nul(str('my reaction')), 'audience?': oneOfStr(['contacts', 'except', 'everyone', 'selected'], 'mine only'), 'people?': arr(str(), 'mine only: chosen / excepted people'), 'views?': int('mine only'), 'muted?': bool('I muted its author'),
    'sealed?': bool('end-to-end encrypted: url / thumb / text / gradient are empty; decrypt `file`, `thumbFile` and `cipher` with the story key from the inbox (kind story, room story:<id>)'),
    'cipher?': nul(obj({ v: int(), b: str('base64') }, 'sealed: the text, caption and colours')),
    'file?': nul(obj({ url: url('Encrypted story file'), size: nul(int()), sha256: nul(str('hex')) })), 'thumbFile?': nul(obj({ url: url('Encrypted thumbnail'), size: nul(int()), sha256: nul(str('hex')) })), 'overlayFile?': nul(obj({ url: url('Encrypted drawing on a video (transparent PNG)'), size: nul(int()), sha256: nul(str('hex')) })) }),
  StoryAuthor: obj({ uid: str(), items: arr(ref('StoryItem'), 'oldest first'), unseen: bool(), last: ms('newest story'), 'muted?': bool('I muted them: shown last, no "new" ring') }),
  CallInfo: obj({ id: str(), with: str('the other member'), out: bool('I called'), kind: oneOfStr(['voice', 'video']), status: oneOfStr(['ringing', 'accepted', 'ended', 'missed', 'declined', 'cancelled', 'busy', 'failed']), at: ms(''), duration: int('seconds') }),
  GroupCallPerson: obj({ uid: str(), sid: str('this visit: a new one means a new link'), cam: bool('camera on'), mic: bool('false: muted') }),
  GroupCallRing: obj({ uid: str('their phone rings'), by: str('who asked them in') }),
  GroupCall: obj({ id: str(), room: str('g:<roomId>; without a group a name of its own (g:call-…), not a room'), kind: oneOfStr(['voice', 'video']), by: nul(str('who started it')), at: ms('started'), status: oneOfStr(['live', 'ended']), people: arr(ref('GroupCallPerson'), 'who is in it now, first come first (≤ 8, 4 cameras)'), 'since?': ms('a second person came in: the timer'), 'duration?': int('ended: seconds talked'), 'invited?': arr(str(), 'only for a call without a group: everybody asked into it'), 'ringing?': arr(ref('GroupCallRing'), 'without a group: whose phone rings now') }, 'A call in a group.'),
  GroupCallInfo: obj({ id: str(), room: str('g:<roomId>'), 'invited?': arr(str(), 'a call without a group: everybody asked into it'), kind: oneOfStr(['voice', 'video']), by: nul(str('who started it')), at: ms(''), duration: int('seconds; 0 = nobody came'), joined: int('how many took part'), missed: bool('it rang here and I did not go in') }, 'A group call in my history.'),
  IceServer: obj({ urls: arr(str()), 'username?': str(), 'credential?': str() }, 'RTCIceServer (STUN, or TURN with short-lived credentials)'),
  IceCandidate: obj({ candidate: str(), 'sdpMid?': nul(str()), 'sdpMLineIndex?': nul(int()) }, 'RTCIceCandidate as JSON'),
  RoomMemberRow: obj({ uid: str(), status: str('member · requested · invited'), admin: bool(), owner: bool(), 'team?': bool('the team account that made it'), 'answers?': map(str()) }),

  // ---- presence
  Presence: obj({ room: nul(str('app conversation id on screen')), typing: bool(), uid: nul(str()) }),
  Peer: obj({ c: str('connection id'), by: nul(str('person id; null = guest')), presence: ref('Presence') }, 'One open connection (online, room, typing).'),
  Receipt: obj({ room: str('stored conversation id'), reader: str('member id, or "team"'), delivered: ms('delivered up to'), read: ms('read up to') }),

  // ---- matches
  Match: obj({
    id: id('match id'), sport: str(), 'league?': str(), home: str(), away: str(),
    status: oneOfStr(['upcoming', 'live', 'ft']),
    'minute?': nul(int()), 'hs?': nul(int('home score')), 'as?': nul(int('away score')),
    'o1?': nul(num('odds home')), 'ox?': nul(num('odds draw')), 'o2?': nul(num('odds away')),
    'startsAt?': nul(str('ISO date')),
    'hl?': str('home logo URL'), 'al?': str('away logo URL'), 'ph?': str('period code: HT, ET, P…'),
    'co?': str('country'), 'll?': str('competition logo URL'), 'dt?': int('1 = statistics available (match-api detail)'),
    'p1?': nul(num('odds before kick-off, home')), 'px?': nul(num()), 'p2?': nul(num()),
    'on?': int('1 = on the board right now (match-api only)'),
  }),
  MatchChoices: obj({ sports: arr(str()), countries: arr(str()), leagues: arr(str()) }),

  // ---- configuration
  Language: obj({ code: str(), name: str(), nativeName: str(), dir: oneOfStr(['ltr', 'rtl']), isDefault: bool(), iconUrl: nul(str()) }),
  HouseRule: obj({ icon: str(), title: str(), body: str() }),
  ChatSettings: obj({
    slowSeconds: int('slow mode between two messages'), voiceMax: int('longest voice message, seconds'), maxLength: int('longest text'),
    bannedWords: arr(str()), rules: arr(ref('HouseRule'), 'Terms and agreements, already in this language'),
    'loungeTeamOnly?': bool(), 'loungeMedia?': ref('RoomMedia'),
    'pmPictures?': bool(), 'pmVoice?': bool(), 'pmForward?': bool(),
  }),
  TeamSticker: obj({ name: str(), url: url('Sticker') }),
  Wallpaper: obj({ id: str(), name: str(), url: url('Wallpaper'), mode: oneOfStr(['cover', 'tile']), dim: num('darkening in percent, 0–70') }),
  PushInfo: obj({ web: nul(str('VAPID key for browsers')), native: arr(oneOfStr(NATIVE_PUSH_KINDS), 'phone services this server can send through (`test`: development only, PUSH_TEST=on)') }),
  Session: obj(SESSION_FIELDS),
  MySticker: obj({ id: str(), url: url('Sticker') }),
}

/* ---------- the live stream: one object per event type, told apart by `type` ---------- */

const ev = (type: string, props: Record<string, Schema>, description: string) => obj({ type: { type: 'string', const: type }, ...props }, description)
export const EVENTS: Record<string, Schema> = {
  HelloEvent: ev('hello', {
    conn: str('this connection\'s id: send it with every `presence` call'),
    uid: nul(str('my id; null for guests')),
    staff: bool('I am the team'), canPost: bool(), canEdit: bool('team moderation tools'),
    me: nul(ref('Me')), rulesAccepted: bool('kept for older apps; nothing is blocked on it any more'),
    perms: ref('Perms'),
    messages: arr(ref('Message'), 'latest 40 of the lounge and of each board match room'),
    myDm: arr(ref('Message'), 'members: latest 40 of my help chat'),
    pms: arr(ref('PmRel')),
    pmMsgs: map(arr(ref('Message')), 'other member id → latest 40 of that private chat'),
    groups: arr(ref('Group')),
    gMsgs: map(arr(ref('Message')), 'room id → latest 40'),
    'threads?': map(ref('ThreadInfo'), 'team only: member id → help chat'),
    agent: ref('Agent'),
    muted: map(bool(), 'members who can\'t post right now'),
    'reports?': map(int(), 'team only: open reports per message id'),
    myReports: arr(str(), 'messages I reported'),
    receipts: arr(ref('Receipt')),
    profiles: ref('Profiles'),
    peers: arr(ref('Peer'), 'everyone connected now'),
    'gcalls?': arr(ref('GroupCall'), 'calls that are on in my groups (absent: none)'),
    'cursor?': int('sync position of this snapshot: pass it to `sync` later (servers before sync: missing)'),
  }, 'First event of every connection: everything to draw the chat. On reconnect, replace all state with it.'),
  MsgEvent: ev('msg', { m: ref('Message'), 'profiles?': ref('Profiles') }, 'New or changed message: find by id or clientId and replace, else append; m.deleted → remove.'),
  ThreadEvent: ev('thread', { uid: str(), info: ref('ThreadInfo'), profiles: ref('Profiles') }, 'Team: a help chat got a message.'),
  ProfilesEvent: ev('profiles', { profiles: ref('Profiles') }, 'Someone changed name / photo / badge: merge.'),
  AgentEvent: ev('agent', { agent: ref('Agent') }, 'The team member shown in help chats changed or was seen.'),
  ModEvent: ev('mod', { muted: map(bool()) }, 'Replace the muted map.'),
  AccessEvent: ev('access', { canPost: bool() }, 'My posting right changed.'),
  ReportsEvent: ev('reports', { counts: map(int()) }, 'Team: open report counts.'),
  MyReportsEvent: ev('myReports', { ids: arr(str()) }, 'Messages I reported.'),
  MatchesEvent: ev('matches', { matches: arr(ref('Match')) }, 'The board changed (scores, minutes, new or finished matches).'),
  PeersDeltaEvent: ev('peersDelta', { set: arr(ref('Peer')), del: arr(str('connection id gone')) }, 'Only the connections that changed (batched 250 ms – 2 s).'),
  ReceiptEvent: ev('receipt', { receipt: ref('Receipt') }, 'A delivered / read position moved: update the ticks.'),
  GroupsEvent: ev('groups', {}, 'A room or membership changed: call `groups` with `have`.'),
  RolesChangedEvent: ev('rolesChanged', {}, 'Reconnect the stream (fresh rights and badges).'),
  PmEvent: ev('pm', { uid: str(), rel: ref('PmRel'), 'profiles?': ref('Profiles') }, 'A private-chat relation changed (status none = removed).'),
  AuthCodeEvent: ev('authCode', { id: str('challenge id'), code: str('the code to show'), device: obj({ name: str(), platform: nul(str()) }), at: ms(''), expiresAt: ms('') }, 'Someone is signing in to my account on another device: show the code (and "It wasn\'t me": auth-deny).'),
  SignedOutEvent: ev('signedOut', { reason: oneOfStr(['replaced', 'removed', 'main'], 'replaced by another phone · signed out from the main phone · the main phone signed out'), device: obj({ name: str(), platform: nul(str()) }) }, 'My account was signed in on another device: this one is signed out (drop the token, go to Welcome).'),
  SecurityEvent: ev('security', { what: oneOfStr(['twoStepReset']), at: ms('when it happens') }, 'Someone asked to remove my two-step password (stop it: two-step-reset-cancel).'),
  KeyChangedEvent: ev('keyChanged', { uid: str() }, 'A contact\'s encryption identity changed (new device): new session, and show "security code changed".'),
  DevicesChangedEvent: ev('devicesChanged', { uid: str() }, 'A contact (or I) linked a device or signed one out: ask `keys-devices` before sealing the next message.'),
  DeviceLinkEvent: ev('deviceLink', { id: str('device id'), device: obj({ name: str(), platform: nul(str()) }) }, 'Main phone: a device waits for my approval (`devices`, `device-approve`, `device-remove`).'),
  CallTakenEvent: ev('callTaken', { id: str() }, 'I answered this call on another device: stop ringing.'),
  KeysLowEvent: ev('keysLow', { count: int() }, 'Few one-time pre-keys left: upload more (keys-upload).'),
  E2eeInboxEvent: ev('e2eeInbox', { id: str(), from: str(), kind: str(), room: nul(str()), 'n?': int('for which of my devices') }, 'A sealed box is waiting: take it with `inbox`.'),
  StoriesEvent: ev('stories', { uid: str('author') }, 'Stories changed: refresh the feed (`stories`).'),
  StoryViewEvent: ev('storyView', { id: str('story id'), uid: str('viewer'), reaction: str() }, 'Someone reacted to my story.'),
  CallEvent: ev('call', { id: str(), from: str(), kind: oneOfStr(['voice', 'video']), sdp: str('the offer'), at: ms('') }, 'An incoming call: ring; then call-ring, and call-answer or call-end.'),
  CallStateEvent: ev('callState', { id: str(), state: oneOfStr(['ringing']) }, 'The other phone is ringing.'),
  CallAnswerEvent: ev('callAnswer', { id: str(), sdp: str('the answer') }, 'The call was picked up.'),
  CallIceEvent: ev('callIce', { id: str(), candidates: arr(ref('IceCandidate')) }, 'Connection candidates from the other phone.'),
  CallSdpEvent: ev('callSdp', { id: str(), sdp: str(), sdpType: oneOfStr(['offer', 'answer']), 'kind?': oneOfStr(['voice', 'video']) }, 'A new offer / answer during the call (renegotiation).'),
  CallEndEvent: ev('callEnd', { id: str(), status: str(), duration: int('seconds'), by: nul(str()) }, 'The call ended.'),
  CallMovedEvent: ev('callMoved', { id: str('our one-to-one call'), to: str('the call it goes on in: gcall-join') }, 'The other one added people to our call: keep its sound until the new links stand.'),
  GroupCallEvent: ev('gcall', { call: ref('GroupCall'), 'ring?': bool('ring: it just started in a small group'), profiles: ref('Profiles') }, 'A group call started, ended, or someone came in, left, or changed camera or microphone. Replace what I hold; drop links to people (or visits) no longer in it.'),
  GroupCallSignalEvent: ev('gcallSignal', { id: str(), from: str(), sid: str('their visit'), toSid: str('mine: ignore one for an older visit'), 'sdp?': str(), 'sdpType?': oneOfStr(['offer', 'answer']), 'candidates?': arr(ref('IceCandidate')) }, 'WebRTC details from one person of the group call.'),
  ErrorEvent: ev('error', {}, 'The hello failed: show "unavailable", reconnect later.'),
}
const EVENT_TYPE: Record<string, string> = Object.fromEntries(Object.entries(EVENTS).map(([name, s]) => [((s.properties as Record<string, Schema>).type.const as string), name]))
EVENTS.StreamEvent = {
  description: 'Any event of GET /chat-api/stream (`data: <json>` lines). Ignore unknown types: new ones may be added.',
  oneOf: Object.keys(EVENTS).map(ref),
  discriminator: { propertyName: 'type', mapping: Object.fromEntries(Object.entries(EVENT_TYPE).map(([t, n]) => [t, `#/components/schemas/${n}`])) },
}
