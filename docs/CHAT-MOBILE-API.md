# TalkBie Chat — complete function reference for the mobile app

This page lists **everything the chat can do today**: every API call, every live event, every rule and limit, and which
screen uses what. It was written from the code (`src/chat/*`, `src/app/chat-api/*`, `src/collections/chat/*`,
`src/globals/ChatSettings.ts`, `src/site/engine/chatBackend.ts`, `src/site/engine/engine.ts`, `public/sw.js`), not from
memory: where the website does something in the browser only (themes, photo editor…), this page says so.

Contents
1. [How the chat works (60-second overview)](#1-how-the-chat-works-60-second-overview)
2. [Before you start: what the server does for a native app](#2-before-you-start-what-the-server-does-for-a-native-app)
3. [Connecting: base URL, language, sign-in token, errors](#3-connecting-base-url-language-sign-in-token-errors)
4. [Conversation ids (the most important table)](#4-conversation-ids-the-most-important-table)
5. [Who may do what (permissions)](#5-who-may-do-what-permissions)
6. [Data shapes (TypeScript)](#6-data-shapes-typescript)
7. [The live stream (`GET /chat-api/stream`)](#7-the-live-stream-get-chat-apistream)
8. [Every API action, grouped by feature](#8-every-api-action-grouped-by-feature)
9. [Files: pictures, voice messages, avatars, stickers](#9-files-pictures-voice-messages-avatars-stickers)
10. [Message rules (checked before sending)](#10-message-rules-checked-before-sending)
11. [All limits and numbers](#11-all-limits-and-numbers)
12. [Client-side features of the website to rebuild in the app](#12-client-side-features-of-the-website-to-rebuild-in-the-app)
13. [Screens: what each one needs](#13-screens-what-each-one-needs)
14. [Settings the team controls (back office) that change the app](#14-settings-the-team-controls-back-office-that-change-the-app)
15. [Ideas to make people choose our chat over WhatsApp / Telegram](#15-ideas-to-make-people-choose-our-chat-over-whatsapp--telegram)
16. [Checklist before release](#16-checklist-before-release)

---

## 1. How the chat works (60-second overview)

- **Server:** Next.js + Payload CMS + MongoDB. Chat code lives in `src/chat/`.
- **Live updates:** one **Server-Sent Events** stream per open app/tab: `GET /chat-api/stream?locale=xx`. The first
  event (`hello`) contains everything needed to draw the chat; later events are small changes (new message, someone came
  online, a reaction…).
- **Actions:** `POST /chat-api/<action>` with a JSON body (pictures, voice, avatars, stickers, room photos: multipart).
  Answer: `{ "ok": true, ... }` or `{ "error": "<message already translated into the user's language>" }`.
- **Sending a message does not return the message.** It returns `{ ok: true, id }`; the message itself arrives through
  the stream (`msg` event) to everyone, the sender included — with the sender's `clientId`, so the app replaces its
  optimistic bubble.
- **Kinds of people:** `anon` (signed out: can read public rooms), `member` (a fan account, collection `members`),
  `staff` (a back-office account with the moderator or owner role: "the team" / "the partner").
- **Kinds of conversations:** the **Community lounge**, one **room per match** on the board, the member's private **help
  chat with the team**, **private chats between two members** (consent first), and **groups / channels**.
- **Message texts are encrypted in the database** (AES-256-GCM, one key per conversation). Apps see plain text; nothing
  to do on the app side. Consequence: the server cannot search message text.

---

## 2. Before you start: what the server does for a native app

The chat was built for the website. Three server gaps blocked a native app; **all three are done (2026-12-12)**. Gap #4
is a rule for the app (nothing to change on the server).

| # | Gap | Status | What the app does |
|---|---|---|---|
| 1 | Sign-in gave the token only as a cookie, and in production Payload ignores that cookie from a native app (Origin / CSRF checks), so the app counted as **signed out**. | **Done** | Send header **`x-oc-client: app`** on `login`, `signup`, `reset` → the answer has `{ ok, name, token, exp }` (`exp` = Unix seconds, 30 days). Keep the token in Keychain / Keystore and send **`Authorization: JWT <token>`** on every request, the stream and file downloads. Renew with `refresh` when less than ~7 days are left. `logout` ends this sign-in on the server (the token stops working). The website never receives the token (cookie only). |
| 2 | No endpoint for the chat's configuration (the website gets it rendered into the page). | **Done** | `GET /chat-api/config?locale=xx` (public, cached 60 s): texts, settings, rules, stickers, wallpapers, matches, theme, languages, notifications. See §3.1. |
| 3 | Notifications were Web Push only. | **Done** | Expo, FCM (Android) and APNs (iOS) are supported. `push-subscribe { native: { kind, token, platform }, locale }`. Which services work: `config.push.native`. See §8.7. Server settings: docs/NOTIFICATIONS.md → Mobile app. |
| 4 | **"Who is looking at this chat" is tied to the stream connection id.** | The server skips notifications for people who have the conversation on screen (`presence.room`). When the app goes to the background the stream may stay open for a while. | The app **must** send `presence { room: null }` when it goes to the background, and close the stream after ~30 s in the background (iOS kills it anyway). Nothing to change on the server. |

Nice to have (not blockers): a `config`-style `GET /chat-api/me` (profile, role, settings, push prefs, pmPolicy in one
call), a dedicated `edit` action (see §15), and returning the created message in `send` (saves a round trip on slow
networks).

---

## 3. Connecting: base URL, language, sign-in token, errors

| Item | Value |
|---|---|
| Base URL | `https://api.<your-domain>` — the API server (its `NEXT_PUBLIC_SERVER_URL`). Locally `http://localhost:3001` (from a phone or emulator: the Mac's LAN address, e.g. `http://192.168.1.20:3001`; Android emulator: `http://10.0.2.2:3001`) |
| Try it | **`https://api.<your-domain>/docs`** — Swagger page with every action: sign in there (send `x-oc-client: app`), press *Authorize* with the token, then call any action. Raw description: `/docs/openapi.json` (import into Postman / Insomnia, or generate a client) |
| File URLs | A file URL is either full (`https://…`, e.g. from the R2 CDN) or **relative** (`/api/chat-images/file/…`, `/brand/…`): if it starts with `/`, prefix the base URL. Private chat files need the `Authorization` header too |
| Actions | `POST /chat-api/<action>` — `content-type: application/json` is **required** (else `415`) |
| Uploads | `POST /chat-api/image` · `/voice` · `/avatar` · `/sticker` · `/room-photo` — `multipart/form-data`. If an `Origin` header is sent it must be our host (native apps normally send none). |
| Language | header `x-oc-locale: en` (any enabled language code; unknown → default language). Error messages come back in that language. For the stream: `?locale=en`. |
| Auth (native) | header `Authorization: JWT <token>` (or `Bearer <token>`) on **every** request, the stream and file downloads. Token lifetime: **30 days** (`exp`). Get it by sending `x-oc-client: app` on `login` / `signup` / `reset`; renew with `refresh`. |
| App header | `x-oc-client: app` on sign-in calls (needed to receive the token; harmless on the others). |
| Configuration | `GET /chat-api/config?locale=en` — see §3.1. |
| Team accounts | Team members (back-office accounts) do **not** use `login`: they sign in with `POST /api/users/login { email, password }` → `{ token, exp, user: { id, email, name, roles } }`, then use that token the same way (`Authorization: JWT <token>`). The stream then says `staff: true`. |
| Test accounts | Not in production: `pnpm seed:test` (again = reset; `--remove` deletes them) makes `ana@talkbie.test` (has the role "Test: creator"), `ben@…`, `cleo@…` (anyone may message her), all with password `talkbie-test-1`, rules accepted, Ana ↔ Ben already chatting; and `team@talkbie.test` as moderator when a team account exists. Listed on `/docs` too. |
| Postman | `docs/api/oddsclub.postman_collection.json` (generated with the spec): variables `baseUrl`, `token`, `locale`; the sign-in calls save the token by themselves. |
| Typed description | `docs/api/openapi.json`: every action has typed input, answer and **error list** (status → the error texts it can give); the stream events are the `StreamEvent` schema. The Flutter client is generated from it (`apps/mobile/lib/services/api/generated/`, `pnpm api:docs`); CI fails when the spec or the client is out of date or a change would break the app (`pnpm api:check`). |
| Auth (website) | cookie `payload-token` (SameSite=Lax), set by `login` / `signup` / `reset`, cleared by `logout`. |
| Matches data | `GET /match-api/list?status=ft|live|upcoming|all&sport=&country=&league=&q=&page=1&limit=24` and `GET /match-api/detail?id=<matchId>` (public, cached). |

### 3.1 Configuration (`GET /chat-api/config?locale=xx`)

Public, the same for everyone, cached 60 s. Ask on app start and when the language changes; keep the last copy for
offline starts. Unknown language → the default one (`locale` in the answer says which).

```jsonc
{
  "ok": true,
  "locale": "fr", "defaultLocale": "en", "dir": "ltr",           // dir: "rtl" for right-to-left languages
  "languages": [{ "code", "name", "nativeName", "dir", "isDefault", "iconUrl" }],
  "siteName": "TalkBie", "agentName": "Ana" | null,
  "chat": {
    "slowSeconds", "voiceMax", "maxLength", "bannedWords": string[],
    "rules": [{ "icon", "title", "body" }],                       // house rules, already in this language
    "loungeTeamOnly", "loungeMedia": { "view", "save" },
    "pmPictures", "pmVoice", "pmForward"
  },
  "strings": { "chat.title": "…", … },                            // every UI text in this language (≈ 850 keys)
  "stickers": [{ "name", "url" }],                                 // team stickers (photo editor)
  "wallpapers": [{ "id", "name", "url", "mode": "cover" | "tile", "dim" (percent, 0–70) }],
  "matches": [ … ],                                                // the board's matches, as on the website
  "theme": { "dark": true, "--g": "#0A2140", "--a": "#7CC242", "--ln": "#D6E6FF1F", …, "bubble": "classic", "wallpaper": "dots" }, // the Navy chat theme in the back office's colours (#RRGGBB or #RRGGBBAA), always readable
  "push": { "web": "<VAPID key>" | null, "native": ["expo" | "fcm" | "apns"] }
}
```

### Answers and errors

```jsonc
// success
{ "ok": true, /* action-specific fields */ }
// failure (HTTP status ≠ 200)
{ "error": "Slow mode: wait 4 s" }   // already translated: show it as it is (the app: a line of the page)
```

| Status | Meaning in the chat |
|---|---|
| 400 | Refused (rules, bad input, wrong type of file) |
| 401 | Must be signed in (`chat.signInToJoin`) or wrong email/password |
| 403 | Not allowed (muted, banned, rules not accepted, channel, no right in the role, media off…) |
| 404 | Gone or invisible (message deleted, room archived / hidden, unknown action, bad invite link) |
| 409 | Name / email already used, or a request already answered |
| 415 | Body is not JSON |
| 429 | Too fast / too many (slow mode, login locked, too many requests, too many rooms / stickers) |
| 500 | Server error (`auth.err.generic`) |
| 503 | Notifications not set up on this server (`push.err.off`) |

---

## 4. Conversation ids (the most important table)

The server **stores** conversations under one name and the **apps call them** by another (so a member's "chat with
the team" and the staff's view of it are the same stored conversation). Use the **app id** everywhere in the app
(presence, receipts, history, forward targets, deep links). The stream's `msg.m.room` is the **stored** id — convert it.

| Conversation | Stored id (`m.room` in events) | App id (presence / receipt / history / forward) | How to send to it (`send` body) | Web URL (deep link) |
|---|---|---|---|---|
| Community lounge | `lounge` | `lounge` | `{ room: "lounge" }` (or no room) | `/<lang>/chat/lounge` |
| Match room | `<matchId>` (24 hex) | `<matchId>` | `{ room: "<matchId>" }` | `/<lang>/chat/<matchId>` |
| Group / channel | `g:<roomId>` | `g:<roomId>` | `{ room: "g:<roomId>" }` | `/<lang>/chat/g-<roomId>` |
| Member ↔ member private chat | `pm:<idA>_<idB>` (ids sorted) | `pm:<otherMemberId>` | `{ pmTo: "<otherMemberId>" }` | `/<lang>/chat/pm-<otherMemberId>` |
| Member's help chat with the team (member side) | `dm:<memberId>` | `support` | `{ dmTo: "<myMemberId>" }` | `/<lang>/chat/team-<memberId>` (old: `/chat/support`) |
| Same help chat (staff side) | `dm:<memberId>` | `sup:<memberId>` | `{ dmTo: "<memberId>" }` | `/<lang>/chat/sup-<memberId>` |
| Invite link | — | — | `join-link { token }` | `/<lang>/chat/join-<token>` |
| Room list | — | — | — | `/<lang>/chat` |

Conversion of a stored id to the app id (same as `view()` in `chatBackend.ts`):

```ts
function appRoom(stored: string, me: { uid: string; staff: boolean }): string | null {
  if (stored.startsWith('dm:')) { const uid = stored.slice(3); return !me.staff && uid === me.uid ? 'support' : me.staff ? 'sup:' + uid : null }
  if (stored.startsWith('pm:')) { const [a, b] = stored.slice(3).split('_'); return a === me.uid ? 'pm:' + b : b === me.uid ? 'pm:' + a : null }
  return stored   // lounge, <matchId>, g:<id>
}
```

Presence `room` must match `/^(lounge|support|(sup|pm|g):[a-f0-9]{24}|[a-f0-9]{24})$/i`, otherwise it is stored as `null`.

---

## 5. Who may do what (permissions)

### 5.1 By kind of viewer

| Action | Signed out (anon) | Member | Team (staff) |
|---|---|---|---|
| Read lounge & match rooms | ✓ | ✓ | ✓ |
| Read public groups with "read before joining" | ✓ (visibility = public) | ✓ | ✓ every room |
| Post | ✗ | ✓ after accepting house rules, not muted/banned | ✓ everywhere |
| Help chat with the team | ✗ | ✓ own one | ✓ all of them (`threads`) |
| Private chats with members | ✗ | ✓ if role allows (`privateChats`) | ✗ (team uses help chats) |
| Pictures / voice | ✗ | help chat: always · private chats: Chat settings · lounge/matches/groups: role right `sendPictures` | ✓ |
| Links, emails, phones, promo codes in text | ✗ | ✗ (refused) | ✓ |
| Slow mode | — | applies in shared rooms (not help / private chats) | never |
| Delete a message | ✗ | own messages | any message |
| Mute a member | ✗ | ✗ | ✓ (`mute`) |
| Report | ✗ | ✓ (not own) | — |
| Create groups / channels | ✗ | role rights `createGroups` / `createChannels`, max `maxRooms` owned | ✓ |
| Lounge when "post by: team only" | ✗ | ✗ (`chat.err.loungeTeam`) | ✓ |

### 5.2 Member roles (`member-roles`, made by the team)

Each member has one role (none = the default role). `hello.perms` gives the viewer's rights:

```ts
type Perms = {
  roleId: string | null; role: string; color: string   // role name + badge colour
  createGroups: boolean; createChannels: boolean; maxRooms: number
  sendPictures: boolean      // pictures + voice in lounge, match rooms, groups
  privateChats: boolean      // send chat requests (and search people)
  showBadge: boolean         // role name shown next to their name
}
```
If no role exists at all: Member / no groups / no pictures / private chats on. Staff: everything, `privateChats: false`.
When a member's role (or a role's rights) changes the stream sends `rolesChanged` → **reconnect** to get fresh `perms`.

### 5.3 Moderation states of a member

| status | Can read | Can post | What the app shows |
|---|---|---|---|
| active | ✓ | ✓ (after rules) | — |
| muted (with optional `mutedUntil`) | ✓ | ✗ until expiry | `chat.mutedToast`; muted ids are in `hello.muted` / `mod` event |
| banned | ✓ | ✗ (`canPost: false`, `access` event) | `chat.gate.readOnly`; the account's open streams are closed when deleted |

### 5.4 Groups & channels

| Setting | Values | Effect |
|---|---|---|
| `kind` | `group` · `channel` | channel: only the owner, co-admins and the team post; members ("followers") read & react. Set when it is made, never changed. **Words:** a text with a twin `<key>.channel` is said with the twin for a channel (`packages/shared/room-key.ts`; in the app `roomText(kind, key)`) |
| `join` | `open` · `request` · `invite` | open: one tap · request: an admin accepts · invite: only invited people (or invite link) |
| `vis` | `public` · `members` · `hidden` | who sees it in the list: everyone / signed-in / only members & invited |
| `preview` | bool | non-members who can see it can read it before joining |
| `media` | `{ view: everyone|members|team|none, save: bool }` | who sees pictures/voice; `save:false` hides Save (`nosave` on messages) |
| `forward` | bool | its messages can be forwarded |
| `questions` | up to 8 | asked when joining; `required` ones must be answered to post |
| roles inside | owner · admin (co-admin) · member | owner/admins: edit, members, invite link; owner (or team): archive/delete, make admins |

A member who joined without answering required questions (invite link, auto-add, questions added later) has
`answered: false` and `canPost: false` until they answer (`group-answers`).

---

## 6. Data shapes (TypeScript)

Copy these into the app. Ids are MongoDB ObjectIds (24 hex chars). Times are **milliseconds since 1970** unless named
`...At` (ISO string).

```ts
/** A message as the app receives it (stream `msg`, `hello`, `history`, `groups`, `thread`). */
type WireMsg = {
  id: string
  by: string | null            // author id (member or staff); null = system (match event)
  text: string                 // '' for a picture/voice without caption
  ts: number                   // created time (ms)
  room: string                 // STORED id — convert with appRoom()
  reply: { id: string; by: string | null; text: string; kind?: 'photo' | 'voice'; thumb?: string; dur?: number } | null
  reactions: Record<string /*a name: love like laugh wow sad pray fire clap goal, or the emoji itself: '🎉'*/, Record<string /*uid*/, true>>
  image?: { url: string; w: number; h: number; thumb?: string /* data:image/webp;base64 ~1 KB */; size?: number }
  voice?: { url: string; dur: number /*s*/; peaks: number[] /*0–100, ≤64 bars*/; size?: number }
  expired?: 'photo' | 'voice'  // the file was removed by the media clean-up: show "Photo expired"
  locked?: { kind: 'photo' | 'voice'; why: 'signin' | 'group' | 'team' | 'none' }   // this viewer may not see it
  nosave?: boolean             // saving disabled in this room
  mod?: boolean                // written by the team (show a team badge)
  deleted?: boolean            // only in a `msg` event: remove it from the list
  clientId?: string            // echo of the sender's optimistic id
  fwd?: boolean                // "Forwarded"
  lr?: { by: string; k: string; at: number }   // latest reaction (for the chat list preview)
  ev?: MatchEvent              // goal / card in a match room (no author, no text)
}

type MatchEvent = {
  k: 'goal' | 'own' | 'pen' | 'yellow' | 'red' | 'red2'
  min: number; x?: number | null           // minute (+ added time)
  side: 'home' | 'away'; team: string
  player?: string | null; assist?: string | null
  score?: [number, number] | null          // score right after a goal
  off?: boolean                            // goal cancelled (VAR)
  key: string
}

type Profile = {
  name: string
  color?: string                // name colour
  gradient?: string             // "linear-gradient(135deg, #RRGGBB, #RRGGBB)" when no photo
  avatarUrl?: string            // public URL
  staff?: boolean               // the team
  badge?: { label: string; color: string }   // role badge
  pm?: 'everyone' | 'nobody'    // who may start a private chat with them (absent = ask first)
}

type GroupView = {
  id: string; name: string; description: string; rules: string
  kind: 'group' | 'channel'; join: 'open' | 'request' | 'invite'
  gradient: string | null; photo: string | null
  members: number; requests?: number            // requests: admins only
  status: 'member' | 'requested' | 'invited' | 'none'
  canRead: boolean; canPost: boolean; isAdmin: boolean; isOwner: boolean; owned: boolean   // owned = made by a member
  media: { view: 'everyone' | 'members' | 'team' | 'none'; save: boolean }
  vis: 'public' | 'members' | 'hidden'; preview: boolean
  forward: boolean
  questions: Question[]; answered: boolean; myAnswers?: Record<string, string>
  invitedBy?: string                             // status `invited`: who invites me
  badges?: Record<string /*uid*/, string[]>      // answers shown as badges (only those this viewer may see; changes come with `groups` and `sync`)
  bannedWords?: string[]                         // admins only
}
type Question = { id: string; text: string; kind: 'choice' | 'text'; options: string[]; required: boolean; badge: 'none' | 'admins' | 'everyone' }

/** My relation with another member (private chats). */
type PmRel = { uid: string; status: 'none' | 'pending-out' | 'pending-in' | 'accepted' | 'blocked'; id?: string; note?: string; at?: number; lastSeen?: number }

type Receipt = { room: string /*stored*/; reader: string /*uid or 'team'*/; delivered: number; read: number }   // message times (ms)

type Peer = { c: string /*connection id*/; by: string | null; presence: { room: string | null; typing: boolean; uid: string | null } }

type ThreadInfo = { lastTs: number; lastText: string; lastBy: string | null; lastSeen: number; photo?: boolean; voice?: boolean }   // staff: help chats

type Agent = { uid: string; lastSeen: number; profile: Profile } | null   // the team member members see in their help chat

type Match = {   // board match (also `matches` event)
  id: string; sport: string; league?: string; home: string; away: string
  status: 'upcoming' | 'live' | 'ft'; minute?: number | null; hs?: number | null; as?: number | null
  o1?: number | null; ox?: number | null; o2?: number | null; startsAt?: string | null
  hl?: string; al?: string; ph?: string; co?: string; ll?: string; dt?: 1
  p1?: number | null; px?: number | null; p2?: number | null
}
```

---

## 7. The live stream (`GET /chat-api/stream`)

```
GET /chat-api/stream?locale=en
Authorization: JWT <token>           (optional: without it you are a guest)
Accept: text/event-stream
```
- Flutter (the mobile app): open it with `http`/`dio` as a streamed request and split on blank lines (a small SSE parser), so the `Authorization` header can be sent; browsers: `EventSource`.
- Every event is `data: <json>\n\n` with a `type`. A comment `: ping` comes every **20 s**; `retry: 3000`.
- **One stream per app instance.** Reconnect yourself if it closes (the website waits 4 s). On reconnect you get a fresh
  `hello` — replace all state with it.
- If no `hello` after ~12 s, show "chat unavailable" and keep retrying.
- The server drops a connection that hasn't sent `presence` for **150 s** → send `presence` at least **every 60 s**
  while in the foreground.

### 7.1 `hello` — everything at once

| Field | Type | Meaning |
|---|---|---|
| `conn` | string | **This connection's id. Needed for every `presence` call.** |
| `uid` | string \| null | My id (member or staff), null for guests |
| `staff` | boolean | I am the team |
| `canPost` | boolean | Staff, or a member who isn't banned |
| `canEdit` | boolean | Staff (moderation tools) |
| `me` | `{ name, email, pmPolicy?, seen?, readReceipts? }` \| null | My account (`pmPolicy`, `seen`, `readReceipts`: members only) |
| `rulesAccepted` | boolean | False → show the house-rules gate before the first post / reaction |
| `perms` | Perms | My rights (§5.2) |
| `messages` | WireMsg[] | Latest **40** of the lounge **and** latest 40 of **each** board match room (sorted by time) |
| `myDm` | WireMsg[] | Members: latest 40 of my help chat |
| `pms` | PmRel[] | My private-chat relations (requests both ways, accepted, blocked by me) |
| `pmMsgs` | `{ [otherUid]: WireMsg[] }` | Latest 40 of up to 40 accepted private chats |
| `groups` | GroupView[] | Every group/channel I can see |
| `gMsgs` | `{ [roomId]: WireMsg[] }` | Latest 40 of up to 30 rooms I can read |
| `threads` | `{ [memberUid]: ThreadInfo }` | Staff only: every help chat, newest first |
| `agent` | Agent | Team member shown in help chats ("last seen") |
| `muted` | `{ [uid]: true }` | Members who can't post right now |
| `reports` | `{ [msgId]: number }` | Staff: open report counts per message |
| `myReports` | string[] | Messages I already reported |
| `receipts` | Receipt[] | The other side's delivered/read positions (§8.7) |
| `profiles` | `{ [uid]: Profile }` | Profiles of everyone referenced |
| `peers` | Peer[] | Everyone connected right now whose presence I may see (`privacy`, §8) (online / room / typing) |

### 7.2 Events after `hello`

| `type` | Payload | What the app does |
|---|---|---|
| `msg` | `{ m: WireMsg, profiles? }` | New or changed message (reaction, delete). Find by `id` **or** `clientId` and replace; else append. `m.deleted` → remove. For staff, a `dm:` message of a thread not opened yet only updates the thread list (via `thread`). |
| `thread` | `{ uid, info: ThreadInfo, profiles }` | Staff: a help chat got a message — update the help-chat list |
| `profiles` | `{ profiles }` | Someone changed name / photo / role badge — merge |
| `agent` | `{ agent }` | Team member shown in help chats changed / was seen |
| `mod` | `{ muted }` | Replace the muted map |
| `access` | `{ canPost }` | My posting right changed (banned / unbanned) |
| `reports` | `{ counts }` | Staff: open report counts |
| `myReports` | `{ ids }` | Messages I reported |
| `matches` | `{ matches: Match[] }` | The board changed (score, minute, status, new/finished matches). Finished matches leave the chat. |
| `peersDelta` | `{ set: Peer[], del: string[] }` | Only the connections that changed (online, room, typing). `del` = connection ids gone. Batched 250 ms – 2 s. |
| `receipt` | `{ receipt: Receipt }` | Someone's delivered/read position moved → update ticks |
| `groups` | `{}` | A room or a membership changed → call `groups` with `have` = ids of rooms whose messages you already hold |
| `rolesChanged` | `{}` | Reconnect the stream (fresh rights and badges) |
| `pm` | `{ uid, rel: PmRel, profiles? }` | A private-chat relation changed (`status: 'none'` = removed). Toast on `pending-in` (new request) and on `accepted` after `pending-out`. |
| `error` | `{}` | The hello failed — show "unavailable", reconnect later |

(The website also accepts an old full-list `peers` event; the current server only sends `peersDelta`.)

### 7.3 Online, "last seen", typing — derived from peers

- **Online** = a peer with `by === uid` (not my own connection).
- **In this room** = `presence.room === <app room id>` → the header shows "Ana, Ben and 3 others here".
- **Typing** in a room: `presence.typing && presence.room === roomId`. In one-to-one chats the *other* side's room is
  named from *their* side: in my `support` chat, the team types in `sup:<myUid>`; in `pm:<x>`, x types in `pm:<myUid>`;
  staff in `sup:<m>` sees the member typing in `support` (peer `by === m`).
- **Last seen** = `PmRel.lastSeen` (private chats), `ThreadInfo.lastSeen` (staff), `agent.lastSeen` (help chat).
  Updated by the `seen` action.

---

## 8. Every API action, grouped by feature

`POST /chat-api/<action>`, JSON body. "→" = what comes back besides `ok: true`. 🔒 = needs sign-in. 🛡 = staff only.

### 8.1 Account & sign-in

| Action | Body | → | Notes |
|---|---|---|---|
| `signup` | `{ name, email, password, gradient? }` | `{ name }` + cookie · app (`x-oc-client: app`): `{ name, token, exp }` | name 2–24 chars (letters, numbers, `space _ . ' -` inside), unique, not a team name, no banned content; email valid & unused; password ≥ 8. No gradient → random. Joins every room with "auto-add". |
| `login` | `{ email, password }` | `{ name }` + cookie · app: `{ name, token, exp }` | 8 wrong tries → locked 10 min (`auth.err.locked`, 429) |
| `logout` | `{}` | cookie cleared | Ends this sign-in on the server (the token stops working). App: call `push-unsubscribe` **first**, then `logout`, then forget the token |
| `refresh` 🔒 | `{}` | `{ name, token, exp }` | App: a new token for the same sign-in, 30 more days. Call when less than ~7 days are left. |
| `profile` 🔒 | `{ name?, gradient?, removePhoto? }` | `{}` | Members only. `removePhoto: true` → back to the gradient |
| `avatar` 🔒 (multipart) | `file` | `{ avatarUrl }` | jpeg/png/webp/gif/heic/heif/avif ≤ 5 MB → 512×512 WebP, EXIF/GPS removed |
| `rules` | `{}` | `{}` | Accept the house rules (stores `rulesAcceptedAt`). Required before posting / reacting / requests / joining. |
| `seen` | `{}` | `{}` | Update my "last seen" (call when the app goes to background / closes) |
| `pm-policy` 🔒 | `{ policy: 'request' \| 'everyone' \| 'nobody' }` | `{ policy }` | Who may start a private chat with me |
| `privacy` 🔒 | `{ seen?: 'everyone' \| 'contacts' \| 'nobody', readReceipts?: boolean }` | `{ seen, readReceipts }` | Who sees when I'm online / was last here, and read receipts in private chats. **Both ways**: hidden from someone = I don't see theirs either (`contacts` = accepted private chats). The server leaves hidden people out of `peers` / `peersDelta` and sends `lastSeen: 0`; blocked people never see each other; the team sees everyone. Receipts off on either side: a `read` in a private chat is passed on as `delivered`. Groups always show who has read |

**Forgot password (no email — the team approves in the back office):**

| Action | Body | → | Notes |
|---|---|---|---|
| `forgot` | `{ email, note? }` | `{ id, token }` | **Store `{id, token, email}` on the device** — only this device can finish. 3 requests/email/day. Same answer whether the email exists or not. |
| `reset-status` | `{ id, token }` | `{ status, email }` | `pending` · `approved` · `denied` · `done` · `expired`. Poll it / check on app start. Pending lasts 7 days; after approval 48 h to finish. |
| `reset` | `{ id, token, password }` | `{ name }` + cookie · app: `{ name, token, exp }` | Only when `approved`. Unlocks and signs in. |

### 8.2 Messages

| Action | Body | → | Notes |
|---|---|---|---|
| `send` | `{ text, room? \| dmTo? \| pmTo?, reply?: { id }, clientId?, preview?: '<url>' }` | `{ id }` | Target per §4. `text` trimmed, ≤ settings max length. `clientId`: your optimistic id (≤ 40 chars), echoed in the `msg` event. The quote is always rebuilt from the stored message. |
| `image` (multipart) | `file`, `text?`, `room`/`dmTo`/`pmTo`, `clientId?`, `reply?` (JSON string `{"id":"…"}`), `batch?` | `{ id }` | ≤ 10 MB → WebP ≤ 1600 px + ~1 KB blurred `thumb`. `batch` (4–40 chars `[\w-]`): photos picked together = one album: photos 2–10 within 3 min skip slow mode. |
| `voice` (multipart) | `file`, `duration` (s), `peaks` (JSON array 0–100, ≤ 64), `room`/`dmTo`/`pmTo`, `clientId?`, `reply?` | `{ id }` | `audio/webm` · `ogg` · `mp4` · `x-m4a` · `aac` · `mpeg`; ≤ 4 MB; 0.5 s ≤ duration ≤ voice max (+3 s). iOS: record AAC in `.m4a` (`audio/mp4`). |
| `react` | `{ id, key, on }` | `{}` | `key`: a name (`love ❤️ · like 👍 · laugh 😂 · wow 😮 · sad 😢 · pray 🙏 · fire 🔥 · clap 👏 · goal ⚽`) or any one emoji (`🎉`); an emoji that has a name is kept under its name; anything else is refused. **One reaction per person per message**: a new one replaces the old. `on:false` removes. |
| `remove` | `{ id }` | `{}` | Own message (member) or any (staff). Soft delete → `msg` with `deleted: true` to everyone. |
| `report` 🔒 | `{ id }` | `{}` | Members. Once per message (repeat = silent ok). Reason stored as "other". |
| `pin-message` | `{ id, on }` | `{ pin: number \| null }` | Pins a message for everyone in the chat (`pin` = when). At most **3** per chat: a 4th takes the place of the oldest. Who: both people of an accepted private chat, a group's admins, me in my help chat, the team everywhere. Not for events or calls. Everyone gets the message again (`msg`) with `pin`; its date does not change. |
| `pins` | `{ room }` (app id) | `{ list, profiles }` | The pinned messages, newest pin first; also those older than what the phone holds. Ask when a chat opens. |
| `forward` | `{ id \| ids: string[], to: string[] }` | `{ sent, failed: [{ to, error }] }` | `ids`: up to **30** messages of one chat, sent in the chat's order. Up to **5** targets (app ids: `lounge`, `<matchId>`, `g:<id>`, `pm:<uid>`, `support`, `sup:<uid>`). Copies text / picture / voice, marked `fwd`. Allowed if the source room allows forwarding (private chats: Chat settings; groups: room setting; team: always) and the media isn't locked / no-save. Each target is checked like a normal send. Counts once for slow mode. |
| `history` | `{ room, before }` | `{ list, more, profiles }` | 40 older messages before `before` (ms) of an **app id** room; `more` = there are older ones. Media locked per the room's rule. |
| `profiles` | `{ ids: string[] }` | `{ profiles }` | ≤ 200 ids; unknown ids are left out → show "Deleted user" |

### 8.3 Presence, typing, receipts

| Action | Body | → | Notes |
|---|---|---|---|
| `presence` | `{ conn, room, typing }` | `{}` | `conn` from `hello`. `room`: app id of the conversation **on screen** (null when the list, another screen, or the app is in background). `typing`: the text box has text. Send on change (debounce ~300 ms) and every 60 s as keep-alive. Also decides who gets a notification. |
| `receipt` | `{ items: [{ room, kind: 'delivered' \| 'read', ts }] }` | `{}` | ≤ 50 items. `room`: app id (`support`, `pm:<uid>`, `sup:<uid>`, `g:<id>`). `ts`: time of the newest message from the other side that reached the device (`delivered`) / was on screen (`read`). Positions only move forward. Groups: only their members count. |

**Ticks on my messages** (like WhatsApp), from `receipts` / `receipt` events:
- one-to-one (`support`, `pm:`, `sup:`): `m.ts ≤ read` → ✓✓ blue · `m.ts ≤ delivered` → ✓✓ grey · else ✓ (sent) ·
  optimistic → clock.
- groups: per member position (`reader` = member id) → "read by N" / message info screen.

### 8.4 People & private chats (consent first)

| Action | Body | → | Notes |
|---|---|---|---|
| `people` 🔒 | `{ q, room? }` | `{ people: [{ uid, ...Profile }], profiles }` | Username search, ≥ 2 chars, 20 results, banned excluded. A role without private chats gets `[]` — except a room admin passing `room` (to invite). |
| `chat-request` 🔒 | `{ to, note? }` | `{ status: 'accepted' \| 'pending-out' }` | note ≤ 140 chars (rules apply). Target's policy: `request` → pending · `everyone` → opens at once · `nobody` → refused. If they had already asked me → accepted. The other person is notified once (§8.7): the name, never the note. Limits: 10 pending, 20/day, 7 days after a decline. |
| `chat-respond` 🔒 | `{ uid, action }` | `{}` | `accept` / `decline` (incoming pending) · `cancel` (my pending) · `block` (any state) · `unblock` (only who blocked). A declined request is invisible to both; a block is only visible to the blocker. |

### 8.5 Groups & channels — members

| Action | Body | → | Notes |
|---|---|---|---|
| `groups` | `{ have: string[] }` | `{ groups, gMsgs, profiles }` | Call after a `groups` event. `have`: room ids whose messages you already hold (≤ 200) — those aren't re-sent. A room with status `invited` isn't one of my chats: show its invitation (§8 `invite`), or list it with the requests when no message on this phone has it (`invitedBy` says who). |
| `group-join` | `{ id, answers? }` | `{ status: 'member' \| 'requested' }` | open or invited → member; request → requested; invite-only → refused. `answers`: `{ [questionId]: answer }` (required ones). |
| `group-answers` | `{ id, answers }` | `{}` | Answer / change my answers (members & people waiting) |
| `group-leave` | `{ id }` | `{}` | Leave · cancel my request · decline an invite |
| `room-info` | `{ id }` | `{ id, name, description, rules, kind, join, createdAt, members: [{ uid, role: owner\|admin\|member, team? }], profiles }` | Group info screen, for anyone who can see the room |
| `join-look` | `{ token }` | `{ room: { id, name, description, rules, kind, photo, gradient, members, e2ee, joined } \| null }` | What an invite link leads to, before joining (signed out too). How many are in it, never who. `null`: the link doesn't work. A 404 means a server without this action. |
| `join-link` | `{ token }` | `{ id, name }` | Join with an invite link (works for invite-only rooms). Signed out → sign in first, keep the token. |

### 8.6 Groups & channels — owners / admins

| Action | Body | → | Who |
|---|---|---|---|
| `room-create` | `{ name, description, rules, kind, join, visibility, preview, forward, contact?, post?, links?, gradient?, questions?, bannedWords? }` | `{ id }` | Role rights (§5.2); creator becomes owner + admin. Groups: `contact` members see and can message each other (default on), `post` `everyone` (default) or `admins`, `links` `admins` (default) or `everyone`. `room-update`: left out = kept |
| `room-update` | `{ id, ...same fields }` | `{}` | Owner / admins / team. **Full replace: send every field** (missing description/rules become empty, `join` open, `visibility` public, `preview` false, `forward` on). `questions` / `bannedWords` are kept when not sent. **`kind` never changes:** another one than it has is refused (`rooms.err.kindFixed`); not sent = kept. |
| `room-remove` | `{ id, mode: 'delete' \| 'archive' }` | `{}` | Owner / team. delete = room, memberships, messages and its encryption key erased for good; anything else = archive (hidden, kept) |
| `room-members` | `{ id }` | `{ list: [{ uid, status, admin, owner, team?, answers }], owner, profiles, questions }` | Admins: members, requests, invites + answers |
| `room-member` | `{ id, uid, action }` | `{}` | `invite` · `accept` · `decline` · `remove` (admins) · `admin` / `unadmin` (owner / team; the person must already be a member). Inviting someone who asked to join accepts them; anyone else newly invited is told (§8 `invite`); 403 when one of the two blocked the other. The owner can't be removed. |
| `room-invite` | `{ id, action: 'peek' \| 'get' \| 'reset' \| 'off' }` | `{ token \| null }` | peek = look only · get = create if missing · reset = new link (old stops) · off = no link. Link: `https://<domain>/<lang>/chat/join-<token>` |
| `room-photo` (multipart) | `id`, `file` or `remove=1` | `{ photo }` | Square-cropped 512 px |
| `room-color` | `{ id, gradient }` | `{}` | One of the room colours (strict format `linear-gradient(<deg>deg, #RRGGBB, #RRGGBB)`) |

Field rules: name 2–60 · description ≤ 300 · rules ≤ 1000 (all checked with the message rules) · questions: ≤ 8, text 2–120,
choice 2–12 unique options of ≤ 40, text answers ≤ 30 · bannedWords: ≤ 100 words of ≤ 40 chars (array, or one string
split by lines / commas). Room colours offered: `ROOM_COLORS` in `src/chat/gradient.ts` (10 gradients).

### 8.7 Notifications

| Action | Body | → | Notes |
|---|---|---|---|
| `push-subscribe` 🔒 | browser: `{ sub: { endpoint, keys: { p256dh, auth } }, locale }` · app: `{ native: { kind: 'expo' \| 'fcm' \| 'apns', token, platform: 'ios' \| 'android', draws?, notes? }, locale }` | `{}` | Only kinds listed in `config.push.native` (else 503 `push.err.off`); a bad token → `push.err.device`. Re-send on every app start and after sign-in (the phone may have changed account; one row per phone). |
| `push-unsubscribe` | browser: `{ endpoint }` · app: `{ native: { kind, token } }` | `{}` | Turn off / sign out (before `logout`) |
| `push-prefs` 🔒 | `{}` to read · `{ preview: bool }` · `{ mute: { room: 'g:<id>', on: bool } }` | `{ preview, muted: string[] }` | `preview:false` → lock screen says only "New message". Mute: groups/channels only (≤ 200). |

Who gets notified (`src/chat/push.ts`): private chat → the other person · help chat → member writes: every team
account with notifications · team writes: the member · group/channel → its members unless muted · a **reply to you**
anywhere (also lounge/match rooms, even in a muted group) → you · lounge & match rooms otherwise → nobody. Nobody is
notified for the conversation they have on screen. One notification per conversation (`tag`), newer replaces older.
Payload sent: `{ title, body, tag, url, icon, ts, id }` (`url` = the deep link of §4). Photos: "📷 Photo", voice: "🎤 Voice message".

**On phones** the notification has `title`, `body` and `data: { kind: 'msg', room, id, url }`: `room` is the conversation as the app
names it (`support`, `pm:<id>`, `g:<id>`, `sup:<id>`, `lounge`, a match id) → open it on tap. Grouped per conversation
(APNs `thread-id` / collapse id, Android `tag`). Android channel id: **`messages`** (create it in the app). A phone the
service reports as gone is forgotten by the server.

**Replying from a notification.** Reply is offered only where the person may write (not in a channel they only read, nor
in a lounge kept for the team). *iPhone:* the push carries `category: "message"`; the app registers that category with a
text action. *Android:* a phone that subscribes with `draws: true` gets messages as data only and draws them itself:
`{ kind: 'msg', room, id, url, title, who, said, reply?, hint?, me, channel, failed, until? }` (`reply` absent = no
button; `who` empty = text hidden on the lock screen; `until` = when a disappearing message goes, ms). Without `draws` it
gets a ready-made notification, as before. With `notes: true` (app 1.0.9) the same goes for what is about a person, drawn with their
picture and no Reply: `kind: 'request'` (a chat request: `room: 'requests'` = the Requests page, `id` = who asks) and `kind: 'invite'`
(from someone I don't chat with: `room` = the group). iPhones get them ready-made, without the picture. The reply is an ordinary `send` by the app (`cipher` in encrypted chats).

### 8.8 Personal stickers

| Action | Body | → | Notes |
|---|---|---|---|
| `stickers` 🔒 | `{}` | `{ stickers: [{ id, url }] }` | Mine only (max 60) |
| `sticker` 🔒 (multipart) | `file` | `{ sticker: { id, url } }` | Any picture ≤ 5 MB → 512×512 transparent WebP ≤ 100 KB |
| `sticker-remove` 🔒 | `{ id }` | `{}` | Own only |

Team stickers (for everyone) come from the configuration (`GET /chat-api/config` → `stickers = [{ name, url }]`).
Stickers are placed on a photo in the photo editor, or sent on their own with `sticker-send` (`{ url, room | pmTo | dmTo }`).

### 8.9 Team (staff) only 🛡

| Action | Body | → | Notes |
|---|---|---|---|
| `thread` | `{ uid }` | `{ list, profiles }` | Load one member's help chat (latest 40) when the staff opens it |
| `mute` | `{ uid, on }` | `{}` | Mute (no end date) / unmute a member. Bans and timed mutes are in the back office. |
| `send` with `dmTo` | `{ text, dmTo: '<memberId>' }` | `{ id }` | Answer in a help chat |
| all room admin actions | — | — | On every room |

Staff may write links, codes, contacts; never slowed. The rest of moderation (reports queue, bans, roles, settings)
is in the web back office `/admin` — not needed in the mobile app v1.

### 8.10 Offline: catching up (`sync`) and sending once (`opId`)

For the local database (plan: docs/chat-rebuilding.md §31.12, step 3). The live stream stays the fast path; `sync` is
for coming back online, waking in the background, and filling gaps after a reconnect.

**Cursor.** Every change the server makes (a message sent, edited, deleted or reacted to; a private chat requested or
accepted; a group or membership changed; my pins, folders, teams or "who may write to me" changed; the match board)
gets the next number of one global sequence. `hello.cursor` is the number at the moment of the snapshot (missing on
servers before this change). Keep it with the local data.

| Action | Body | → | Notes |
|---|---|---|---|
| `sync` | `{ cursor, limit? }` | `{ cursor, more, reset?, messages?, deleted?, profiles?, me?, pms?, groups?, matches? }` | Anyone; each viewer only gets what they may read |

- Pull with the stored cursor, save what comes back **and the new `cursor` in the same transaction**, and pull again
  at once while `more` is true (pages of up to 300 changes).
- `messages`: the current state of each new or changed message, once (an edit and three reactions → one copy).
  `deleted`: `[{ id, room }]` to remove (`room` is the stored room id: `lounge`, a match id, `g:<id>`, `pm:<a>:<b>`,
  `dm:<uid>`).
- `me`, `pms`, `groups`, `matches`: sent **whole** when anything in them changed; replace the local copy.
- `reset: true`: the cursor is missing, from another server, or older than the log (kept **14 days**). Drop the local
  copy of the chat, take `hello` again, and keep the `cursor` this answer gives.
- Changes younger than 2 seconds wait for the next pull (so a slower write with a lower number is never skipped);
  the live stream already brought them.
- **One message, many copies.** The same message can come from `hello`, the stream, `sync`, `history` and the phone's
  own copy, in any order. Match them by `id` (my message still on its way: by `clientId`), never add a second one, and
  keep the copy with the highest `up` (the message's last change, any field, ms): an older copy never replaces a
  newer one. A copy without `up` (older servers) replaces the one shown.

**Sending once.** These actions take an optional `opId` (8–64 of `A-Z a-z 0-9 _ -`, one per operation, made on the
phone and kept with it in the outbox): `send`, `image`, `voice`, `sticker-send`, `react`, `edit`, `remove`, `forward`,
`pin-message`, `report`, `profile`, `chat-prefs`, `chat-folders`, `my-teams`, `pm-policy`, `privacy`, `chat-timer`, `once-open`, `predict` (multipart: an `opId` form field).
- The first call runs; a retry with the same opId (for example after a timeout) gets the **first answer** with
  `replayed: true` and runs nothing (no second message).
- A retry while the first is still running: **409** (`chat.err.opBusy`): wait and retry.
- The same opId on a different action, or a malformed one: **400** (`chat.err.opId`).
- A run that failed is forgotten: the same opId can be retried. A run left unfinished for a minute (the server
  restarted) is run again. Opids are kept 7 days per account.

---

### 8.11 Sign-in by code, one main phone and linked devices (`auth-*`, `devices`, `security`, `two-step-*`)

Like WhatsApp / Telegram: no password to sign in. An account has **one main phone** and up to **two devices linked to it**
(see "Linked devices" below). Signing in on another device without linking it signs all the others out at once.

1. `auth-start { email, device: { id, name, platform, app } }` → `{ id, token, via, email, expiresAt, resendIn, device? }`.
   `device.id`: 8–64 of `A-Z a-z 0-9 _ -`, made once when the app is installed and kept (secure storage). `token`: the
   secret of this sign-in, kept in memory and sent with every next step (a code alone is useless without it).
   - `via: 'device'`: another device is signed in → the 6-digit code appears **there** (event `authCode`, a notification,
     and `auth-requests`). Show "Enter the code shown on <device.name>" and a "Send it by email" link
     (`auth-resend { id, token, via: 'email' }`).
   - `via: 'email'`: no device signed in (or the same device again) → the code goes by email.
   Same answer for any email: accounts are not revealed (except which device holds the code). 6 a hour per email.
2. `auth-verify { id, token, code }` (or `{ id, token, link }`, see below) → `next`:
   - `done`: signed in (`token`, `exp`, `name` with `x-oc-client: app`; the website gets the cookie);
   - `password`: the account has a **two-step password** → `auth-password { id, token, password }` (`hint` shown);
     "Forgot?" → `auth-password-forgot` (removed in 7 days unless the signed-in device stops it);
   - `name`: a **new account** → `auth-name { id, token, name, gradient? }` → signed in;
   - `devices` (only when `auth-start` had `device.link: true` and the code came from the main phone): `device` (the main
     phone), `both`, `max` → `auth-devices { id, token, both }`. `both: true` → signed in, `linked: true`; `false` → only this
     device, as step 3. `both: false` in the answer: there are `max` linked devices already (asking anyway: 409).
   5 wrong codes end it; a code works 10 minutes; `auth-resend` after a minute (switching to email: at once), 5 sends.
   `auth-status { id, token }` → stage; refused from the other device (`auth-deny`) → 403.
3. On success the old device gets `signedOut { reason: 'replaced', device }` and its stream closes; its token stops
   working (401), its push sign-ups and its encryption identity go; contacts get `keyChanged`. An email warns the owner.

**Sign-in link.** An email with a code also carries a link to the same sign-in: `https://<site>/signin#<id>.<secret>`
(the secret is after `#`, so it never reaches a server log). With Android App Links / iOS Universal Links set up (the
website serves `/.well-known/assetlinks.json` and `/.well-known/apple-app-site-association` from `ANDROID_CERT_SHA256`
and `APPLE_APP_ID`), tapping it opens the app; the app sends the whole link as `auth-verify { id, token, link }` with
the `id` / `token` it got from `auth-start` (a link opened on another phone or without that sign-in in progress is
useless: show "Type the code instead"). A wrong link counts as a wrong code; a link works once. App setup: Android
intent filter `https://<site>/signin` with `autoVerify`; iOS Associated Domains `applinks:<site>`. Without the app,
the page tells the person to type the code and offers the store badges.

On the device signed in: `authCode` (show the code and "It wasn't me" → `auth-deny { id }`), `auth-requests` (opened
from the notification), `security` (`twoStep`, `hint`, `resetAt`), `two-step-set { password, hint?, current? }`,
`two-step-off { current }`, `two-step-reset-cancel`, `devices` (`current` + last 20 with `endReason`). Two-step: 5 wrong
in a row → locked an hour. `logout` ends this device (the next sign-in code goes by email).

The older `login` / `signup` (email + password, the website) still work for an account with **no device signed in and
no two-step password**, and make the browser the account's device; otherwise `login` answers 409 `auth.err.useCode`.

#### Tokens without codes: the device key

A sign-in token lasts **3 days**, but nobody types a code again until the server ends this phone. Like WhatsApp's
registration, the phone has a key that proves who it is; unlike it, the tokens are short.

| Step | What happens |
|---|---|
| First `auth-start` | The phone makes a **P-256 key pair** (`DeviceKeyService`). The private half (32 bytes) stays in the keychain / keystore and is never sent. The public half goes in `device.key`: the point `04 · x · y` (65 bytes), base64url, 87 characters. |
| Sign-in ends (`auth-verify` / `auth-name` / `auth-password` → `done`) | The key of the challenge becomes the device's `publicKey`; `lastProofAt` starts at 0. The phone remembers that the server has it (`oc.device.keyOnServer`). |
| A token has run out, or runs out within a day | `session-renew { device, at, sig }`. `sig` = base64url of the 64 bytes `r · s` (ECDSA P-256, SHA-256) over the text `oc-renew:v1:<device>:<at>` (`at` = ms now). No token is sent. The answer is `{ token, exp, name }`; the new session replaces this device's old one; the account's other devices keep theirs, and an open stream moves to the new session. |
| A call answers 401 | The network layer asks `SessionService.renew()` (one renewal at a time), then makes the call **once more**. The live stream renews before it connects, and after a 401. |

Answers of `session-renew`: **401** this phone is no longer the account's device (signed out, replaced by another phone,
account deleted, no key on the server): the phone signs out. **409** the phone's clock is off by more than 5 minutes:
nothing ends, the phone tries later. **429** more than 30 proofs a device in 10 minutes. **400** a malformed request.
A proof is accepted once (`at` must be greater than the last one). A phone that cannot reach the server stays signed in.

`device-key-set { key }` is for a sign-in that began **before keys existed**: the server accepts the key once, for the
session that sends it, and refuses (409) a device that already has one (a stolen token cannot swap the key).

What the key protects against: a copied token is good for at most 3 days, and only this phone can ask for the next one.
What it does not: someone who unlocks the phone and uses the app, or who reads the keychain on a rooted / jailbroken
phone. The key is in secure storage, not in the Secure Enclave / StrongBox (non-exportable hardware keys need a
platform channel; a later step).

#### Linked devices (a second phone or a tablet)

| Step | What happens |
|---|---|
| New device | signs in with `both: true`, then `keys-upload` → `{ n, waiting: true }`. `n` is its number: the main phone is 1, linked ones 2 and up, never given twice. Until it is approved it can't send sealed messages, and nobody is told that it exists. |
| Main phone | gets the event `deviceLink { id, device }` and a notification; `keys-count.toApprove` says it again at the next start. `devices.others` has its `identityKey`. |
| Both | show the same 30 digits (`OcLinked.code`, made from both identity keys, the member and `n`). |
| Main phone | `device-approve { id, identityKey, sig }`; `sig` = its identity key's signature over `oc-link:v1:<uid>:<n>:` + the new identity. 409 when the key changed meanwhile: compare again. |
| Everyone concerned | event `devicesChanged { uid }` (also in `sync.devicesChanged`). `keys-devices { uids }` → `{ uid, n, identityKey, linkSig }`; an app must ignore a device whose `linkSig` isn't right. |
| Signing one out | `device-remove { id }`, main phone only → `signedOut { reason: 'removed' }` there. When the main phone signs out, all go (`main`); with a sign-in elsewhere, `replaced`. |

- **Private messages**: `cipher.to` holds a copy for each linked device of the other person and each other device of mine
  (`"<uid>.<n>": { t, b }`). A copy missing → **409**: ask `keys-devices` again and seal again. Without `to` (an old app) the
  message is taken; it is sealed for the main phone only, and the other device asks mine for a copy.
- **Boxes**: `inbox-send` takes `n`; `kind: 'own'` is between my own devices only (copies, history, what I read or deleted).
- **History**: `file` with `own: 'true'` (kept a day, for this member only); its key goes in an `own` box.
- **Calls** ring on every device; the others get `callTaken { id }` when one answers.
- Sign-in codes are shown on the main phone only. Backups are made by the main phone only.
- `keys-count` / `keys-upload` answer `others`: how many other approved devices I have.

### 8.12 End-to-end encryption (private chats, encrypted groups)

Signal protocol on the phone (X3DH + Double Ratchet; Sender Keys in groups). The server never sees private keys or
plain text; it only stores public keys and sealed bytes.

| Action | Body | → | Notes |
|---|---|---|---|
| `keys-upload` | `{ identityKey?, registrationId?, signedPreKey?, preKeys? }` | `{ identity, preKeys, signedPreKeyId, max }` | From the device signed in. ≤ 100 pre-keys a call, 200 kept. A new identity drops the old pre-keys and sends `keyChanged` to contacts |
| `keys-count` | `{}` | same | Upload more below 10 (event `keysLow`) |
| `keys-get` | `{ uid }` or `{ uids (≤ 50), room: 'g:<id>' \| 'story:<id>' }` | `{ bundles, missing }` | Contacts, members of the same encrypted group, or the author and audience of an encrypted story; each bundle uses up one pre-key; `missing` = no keys yet (old app) |
| `send` with `cipher` | `{ pmTo \| room, cipher: { v: 1, t: 'pre'\|'msg'\|'skm', b }, file?, reply?, clientId? }` | `{ id }` | `text` stays ""; the server adds `cipher.d` (sender device). Notifications say "New message" |
| `file` (multipart) | `file`, `kind` (image · voice · video · doc), `sha256`, `pmTo` or `room` | `{ id, url, size, kind, sha256 }` | Encrypted attachment; limits by kind: image / voice 16 MB, video 64 MB, doc 50 MB (+1 MB for the encryption). `sha256` (hex, of the encrypted bytes) is checked when sent and returned on the message (`file.sha256`): check it after downloading. Served as `application/octet-stream`; key inside the cipher; unsent after a day → removed |
| `edit` with `cipher` | `{ id, cipher }` | `{ edited }` | A sealed message is edited by sealing the new text |
| `inbox-send` | `{ to, kind: senderkey\|session\|story\|other, room?, body }` | `{ id }` | Sealed box outside chats (a group's sender key for each member; `story` + `room: 'story:<id>'`: the key of my encrypted story, to someone in its audience); event `e2eeInbox` |
| `inbox` / `inbox-ack` | `{}` / `{ ids }` | `{ items, more }` / `{ removed }` | Take then acknowledge; unclaimed boxes go after 30 days |

- **Private chats**: sealed or plain are both accepted (an old app sends plain); the app seals when the other side has
  keys (`missing` otherwise).
- **Encrypted groups**: `room-create { …, e2ee: true }`, only for a private group (`join` request/invite, `visibility`
  not public); then nobody reads before joining, at most 200 members, and plain messages are refused
  (`e2ee.err.sealedOnly`). Groups carry `e2ee: true`.
- Sealed messages are not forwarded by the server (the phone seals again); a report sends `plain` (what the reporter's
  phone shows), marked as the reporter's copy for the team.

**The phone side** (`lib/services/e2ee_service.dart`, `lib/services/e2ee/`):

- **Address**: `(uid, n)`: the main phone is `(uid, 1)`, linked devices have the next numbers. Keys are made at the first sign-in on a phone
  (identity, signed pre-key, 100 pre-keys, made in a background isolate) and kept in the encrypted phone database
  (tables `e2ee_store`, `e2ee_plain`); more pre-keys on `keysLow` or below 10. Sign-out wipes them.
- **What is sealed** (`cipher.b`) is an *envelope*, JSON in UTF-8:
  `{ v: 1, text, sticker?, image?: F, voice?: F, preview?: { url, title?, desc?, site?, image?, w?, h? },
  quote?: { text, kind?, thumb?, dur? }, fwd?: true }` (`quote`: what the answered message said, for a phone without it), where an attachment
  `F = { url, key, sha, thumb?, w?, h?, dur?, peaks? }`. `fwd` = forwarded by the phone.
- **Attachments**: AES-256-GCM with a fresh 32-byte key per file; the uploaded bytes are `nonce (12) ‖ ciphertext ‖
  tag (16)`; `sha` = SHA-256 hex of those bytes (the `file` call's `sha256`). The receiver downloads, checks `sha`, then
  decrypts into the app's files (`file://` URLs on screen).
- **Private chats**: a session per member (X3DH from `keys-get`); the first messages go as `pre`, then `msg`. The app
  seals only when the other side has keys (`missing` → plain).
- **Encrypted groups**: one sender key per room, named by the room id `g:<id>`. It goes to each member in a sealed box
  (`inbox-send`, kind `senderkey`) before my first message and to newcomers later; when a member leaves, a new key is
  made (they can't read what comes next). A message whose key hasn't arrived waits and opens after `inbox`.
- **Send queue**: the sealed form is kept in the queue row (`sealed`), so a retry sends the same bytes; my own sealed
  messages are kept opened on the phone by the digest of their cipher.
- **Opening**: each message is opened once and kept (`e2ee_plain`); while its key hasn't come, "Waiting for this message. This may
  take a while." with a clock; "This message can't be read on this phone." with a lock when it can't be (soft slanted words,
  `OcUnopened`). Such a message can only be deleted. Nothing from before someone joined an encrypted group was sealed for them:
  the group says since when (`since`), and the app leaves older ones out instead of waiting for them.
- **Security code**: 60 digits (12 groups of 5, the same on both phones), from both identity keys; `keyChanged` →
  a new session and "X's security code changed" in the chat until the code is seen again.
- **Forwarding** a sealed message: the phone sends what it shows again to each chat through the send queue (sealed
  again where that chat is sealed, attachment encrypted again), marked `fwd` inside the envelope.

### 8.13 Stories

`story-post` (multipart: `kind` photo · video · text, `file`, `thumb` (video), `text` ≤ 700, `gradient`, `duration`
≤ 60 s, `audience` contacts · everyone · selected + `people`, `hours` 6 · 12 · 24 · 48, `replies`) → `{ id, expiresAt }`.
Photos ≤ 10 MB (re-encoded, metadata stripped), videos ≤ 50 MB (compressed by the phone). At most 30 running.
`font` (text stories: sans · condensed · plex) and `overlay` (videos: a transparent PNG of the video's shape with the
drawings, text and stickers put on it) come back on each item (`font`, `overlay`). The app paints what was put on a
photo into the photo itself, and shows a video's `overlay` stretched over the video.
`stories` → `{ feed: [{ uid, items, unseen, last }], profiles }` (mine first, then contacts with unseen ones);
`stories-of { uid }` (from a profile: only what I may see); `story-view { id, reaction? }` (`reaction`: any one emoji); `story-viewers { id }`
(author); `story-reply { id, text }` (a message in our private chat with `story` set); `story-delete { id }`.
Events: `stories` (refresh), `storyView` (a reaction). Blocked people never see each other's stories. Ended stories,
their files and views are removed.

**Privacy.** `audience: except` = my contacts except `people`. `story-hide { uids }` (the whole list) or `{ uid, on }`
hides all my stories from people, at once (running ones too); `story-mute { uid, on }` mutes someone's stories (their
feed group comes last, `muted: true`, no "new" ring); `story-settings` → `{ muted, hidden, profiles }`. Chosen people
who aren't contacts see the story in their `stories` feed too. The server enforces all of it.

**Encrypted stories** (any audience but everyone): `story-post` with `sealed=true`; `file` / `thumb` are the encrypted
photo / video / thumbnail (`sha256`, `thumbSha256` checked; no re-encoding), the text, caption and colours go in
`cipher` (`{"v":1,"b":"<base64>"}` ≤ 16 KB). The answer lists `viewers`: send each the story key with
`inbox-send { to, kind: 'story', room: 'story:<id>', body }` (`keys-get { uid, room: 'story:<id>' }` works for people
who aren't contacts). The feed gives `sealed: true`, `cipher`, `file { url, size, sha256 }`, `thumbFile`; `url`,
`thumb`, `text` are empty. Someone added later (a new contact) gets the key from the author's phone when it syncs.
An answer to it (`story-reply`) carries `story.sealed`, without a picture.

**Notifications.** A new story sends its audience a silent push (`data.kind: 'stories'`, nothing shown) so the app
syncs; a new reaction notifies the author ("Ana reacted 🔥 to your story", `data.kind: 'storyReaction'`, `story`,
`uid`). Stories that end are logged for sync, so phones drop them.

### 8.14 Calls (1-to-1 voice and video)

WebRTC between the two phones (encrypted by them); the server rings and relays. Only contacts (accepted private chat).

| Who | Action | → | Other phone gets |
|---|---|---|---|
| caller | `call-start { to, kind, sdp (offer), adds? }` | `{ id, status: ringing\|busy, iceServers }` | `call` + a ringing push (`call: true`: data-only high priority; iPhone VoIP push with `APNS_VOIP=on`; who calls is `caller` on Android, `from` on iPhones; `pic`: their photo) |
| callee | `call-get { id }` (opened from the push) | `{ call, sdp?, candidates?, iceServers }` | — |
| callee | `call-ring { id }` (only once it really rings, also from the push while the app is closed) | `{}` | `callState: ringing` (until then the caller shows "Calling…": `status: ringing` in the answer of `call-start` only means the call is on) |
| callee | `call-answer { id, sdp (answer), adds? }` | `{ iceServers }` | `callAnswer` |
| both | `call-ice { id, candidates }` · `call-update { id, sdp, sdpType, kind? }` | `{}` | `callIce` · `callSdp` |
| either | `call-end { id, reason? }` | `{ status, duration }` | `callEnd` |

45 s unanswered → `missed`. A call leaves a line in the private chat (message with `call`, `by` = caller). History:
`calls { before? }` (the callee sees a cancelled call as missed), `calls-delete { ids }` (mine only). `ice` → STUN/TURN
(TURN with 12-hour credentials when the server has `TURN_URLS` + `TURN_SECRET`).

#### Calls on the phone

- **Where:** the Calls tab (history, call back) and the video / voice buttons in a private chat's header. One call at
  a time: a second call coming in gets `call-end { reason: busy }`.
- **Placing:** microphone (and camera for video) permission → `ice` → the WebRTC offer → `call-start` → the call
  screen ("Calling…", then "Ringing…" on `callState`). `callAnswer` sets their answer ("Connecting…"); the timer starts
  when the two phones connect. Network candidates go out in batches with `call-ice`; theirs (`callIce`) are kept until
  the offer / answer is set.
- **Ringing here:** `call` opens the call screen with Decline / Accept and sends `call-ring`. Accept → `call-get` (offer,
  candidates, ICE servers) → answer → `call-answer`. Decline → `call-end { reason: decline }`.
- **During:** mute, speaker (a video call starts on the speaker, a voice call on the earpiece), camera on / off, flip.
  A `callSdp` offer during the call is answered with `call-update`.
- **More people:** `call-add`: the call goes on as one of several people without a group (§8.21).
- **Ending:** End → `call-end { reason: hangup }`; `callEnd` from the server (the other side, 45 s unanswered) ends it
  here. The screen says why ("Call ended", "Busy on another call", "No answer", "Call declined") for 1.2 s, then closes;
  the history refreshes.
- **Keeping the call up:** WebRTC adapts the bitrate, resolution and frame rate to the network by itself; video
  senders keep the frame rate and lower the sharpness first (`MAINTAIN_FRAMERATE`). When the link drops, the screen says
  "Reconnecting…" (`calls.reconnecting`) and, after 2 s (at once when the phone moved to another network:
  `DataService.networkChanged`), the **caller** sends a new offer that looks for a new path (ICE restart) with
  `call-update { sdpType: offer }`; the other phone answers with `call-update { sdpType: answer }`. Only the caller
  offers, so the two never offer at once. No path within 20 s → `call-end { reason: failed }`. Every 2 s the link's
  round trip and lost sound packets are read (`getStats`): two bad looks in a row (round trip > 450 ms, > 8 % lost, or
  no sound arriving) show "Poor connection" (`calls.poor`), two good ones hide it.
- **Code:** `CallService` (flow + history), `OcCallEngine` / `WebrtcCallEngine` (`flutter_webrtc`; tests use a fake),
  `CallView`. iPhone: background audio so a call goes on with the screen locked. Not yet: ringing when the app is
  closed (needs CallKit / VoIP push and the Android full-screen call notification), a ringtone.


**Ringing when the app is closed.** After sign-in the app registers the phone (`push-subscribe`): Android with its FCM
token, an iPhone with its Apple token and `voip` (PushKit token). A call push (`data.kind = call`, `id`, `from`, `name`,
`video`, `accept`, `decline`, `missed`) rings on the phone's own call screen: Android's full-screen call notification
(background push handler), CallKit on iPhones (VoIP push, AppDelegate). Answer reads the call (`call-get`) and answers
it as usual; Decline sends `call-end decline`. While that screen rings, the app checks `call-get` every 4 s and stops
the ring when the call is no longer ringing (a `missedCall` push does the same on Android). With the app open, the
app's own call screen rings instead. With an Android app that is closed, Decline is sent by the push's own
isolate (`ocDeclineWhileClosed`). Setting it up: `docs/NOTIFICATIONS.md`, "Calls that ring when the app is closed".

### 8.15 Encrypted backup

The phone encrypts its history with a key from a backup password only the member knows. `backup-put` (multipart:
`file` ≤ 100 MB, `keyCheck`, `meta` JSON ≤ 4 KB, `version`, `sha256` of the encrypted file, checked) replaces the
previous one → `{ at, size, sha256 }`; `backup-info` → `{ backup: { url, size, at, version, meta, keyCheck, sha256 } |
null }` (check `sha256` after downloading) (only the owner can download `url`, not even the team); `backup-delete`.

`backup-put` replaces the old backup only once the new file is checked and stored: a failed upload costs nothing.

**What the app puts in it** (`lib/services/backup_service.dart`): only what the server can't give back. Sealed messages
opened on this phone (with the keys of their attachments), messages deleted for me, saved messages, people hidden in a
room, the spoiler shield and what I have read. Messages themselves come from `hello` / `history` / `sync` as usual, so a
restore never brings back one deleted or edited since. Never in it: the phone's Signal keys, tokens, the database key.

**Format, version 1** (`lib/services/backup/oc_backup_file.dart`):
- Key: scrypt(password, salt of 16 bytes, N = 32768, r = 8, p = 3) → 64 bytes: the first 32 encrypt, the last 32
  (base64) are `keyCheck`. The password is never sent or kept.
- `meta`: `{ kdf: "scrypt", n, r, p, salt, messages, app }`. Other settings than these are refused.
- File: `TBK1` · nonce (12) · AES-256-GCM of gzip(JSON) · tag. JSON: `{ v, uid, at, plains: [[key, id, json, at]], hidden:
  [[id, room, at]], phone: { saved, hiddenBy, shield, seen } }`. `uid` must be the account's.

**When**: once a day after a sync (over 2 MB: on Wi-Fi only), by hand, and before signing out. The key sits in the
phone's encrypted database, so a phone that lost its chats has no key and never overwrites a good backup by itself.
**Restore** is offered after signing in, and at start when a signed-in phone has no chats (app installed again).

### 8.16 Sync additions

`sync` also returns `stories: true`, `inbox: true`, `calls: true` (fetch them with their own call) and
`keyChanged: [uids]` (start new sessions with them) when those changed while away.

### 8.17 Videos, documents, link previews, edit history

- **`video`** (multipart): `file` mp4 / mov / webm / 3gp ≤ 64 MB (compress it on the phone first), `duration` ≤ 120 s,
  `width`, `height`, `thumb` (first frame, optional), `text`, `sha256`, plus `room` / `pmTo` / `dmTo`, `reply`,
  `clientId`, `opId`. → `{ id }`. The message has `video { url, dur, w, h, thumb?, size, sha256 }`.
- **`doc`** (multipart): `file` PDF, Word, Excel, PowerPoint, OpenDocument, text, CSV, RTF ≤ 50 MB, `name`, `text`,
  `sha256`, … → `{ id }`. The message has `doc { url, name, mime, size, sha256 }`. A file whose contents don't match
  its type is refused (`chat.err.docType` / `chat.err.videoType`).
- Who may send them: as for pictures; a room whose media rule is "none" takes none. In end-to-end encrypted chats send
  them with `file` (kind video / doc) instead. Media clean-up removes them like pictures (`expired: 'video' | 'doc'`),
  media locks apply (`locked.kind`), replies quote them (`reply.kind`).
- **Link previews**: `link-preview { url }` → `{ preview: { url, title?, desc?, site?, image?, w?, h? } | null }`, fetched by
  the server and kept a day (the people in the chat never contact the site). `image` is the picture itself (WebP data
  URL, at most 640 px and 40 KB, `w` × `h`): it travels in the message, so receivers load nothing again. Local / private addresses, ports other than
  80 / 443 and non-pages give `null`; 20 a minute per person. Encrypted chats: put the preview inside the sealed
  message. Plain chats: `send { …, preview: '<url>' }` attaches it as `preview` (the address must be in the text;
  who may send links: §10). `unsafe: true` with `preview: null`: a known dangerous site, or a short address that leads to one.
  The app says so and doesn't send it; in an encrypted chat only this stops it (the server can't read the message), so there only
  a link whose preview was asked is checked (the first of a message). Show a preview only when its `url`
  is one of the links of the text. An answer from the cache doesn't count towards the 20. The app asks while the link is
  written (at once when pasted) and says so; a message sent before the answer waits up to 8 s for it in the send queue.
- **Edit history**: every `edit` keeps the version before (encrypted like the message; for a sealed message, its
  earlier sealed form). `message-edits { id }` → `{ versions: [{ at, text? | cipher? }] }`, newest first, at most 20,
  for anyone who can read the message. Deleting the message deletes them.

#### Videos and documents on the phone

- **Sending:** `+` offers *Video* and *Document* beside *Photo library* and *Camera*. A video is picked from the library,
  squeezed by `video_compress` (medium quality) and checked: at most 120 s and 64 MB, else the texts `app.videoTooLong`
  / `app.fileTooBig`; its first frame (240 px JPEG) comes from `video_thumbnail`. A document is picked with `file_picker`
  (pdf, doc(x), xls(x), ppt(x), odt / ods / odp, txt, csv, rtf; at most 50 MB; others `app.docType`). Both go through the
  same send queue as photos (`OcOutboxKind.video` / `.doc`: the file in the queue, the frame in the payload as
  `thumbB64`), so they wait offline and survive a restart.
- **Encrypted chats:** the file is encrypted and uploaded with `file` (`kind: video` / `doc`); the sealed envelope has
  `video` / `doc` entries (`url`, `key`, `sha`, `thumb`, `w`, `h`, `dur`, `name`, `mime`, `size`).
- **Downloading (all media: photos, GIFs, videos, voice messages, documents):** nothing of a chat is shown from its web address.
  `MessageFilesService` brings each file to the phone once (checking `sha256`) and everything reads it from there, offline too:
  `want(m)` when it arrives or is on the screen (only if its kind downloads by itself: `DataService.loads`), `bring(m)` for a tap,
  `at(m)` where it is. Encrypted files stay in `E2eeService.mediaDir` (`sealed:<digest>` until then); the others are in
  `message-files/<message id>/<name>` (`ExpiryService.openDir`), deleted with their message. Not here: an arrow with the size; on its
  way: a ring that fills, with a cross. Then a video plays in `MediaViewerView` and a document opens in the phone's viewer (`open_file`).
  Defaults as WhatsApp's: photos and GIFs always, videos and documents on Wi-Fi, voice messages always (no choice).
  Stories: `StoryService.bring`. Stickers and faces: `PictureService` (`OcKeptPicture`).
  Both folders stay out of the phone's own backup (Google, iCloud): `OcNoBackup` (docs/ENCRYPTION.md §9b, "The phone's own backup").
- **Files on their way:** `TransferService` holds how far each one is (a message being sent under its `clientId`, one being
  downloaded under its message's id, a story under `StoryService.postingKey`). `OcMoving` / `OcMovingMark` / `OcMovingText`
  draw it: waiting, preparing 40 %, 2.1 MB of 3.4 MB, almost done; a cross stops it (`OcWatch`), a refusal shows the server's
  reason and a tap tries again. An upload is given up only when nothing moved for 60 s, however long it takes in all.
- **A video is in the chat as soon as it is picked** (`ChatService.sendVideoFrom`), and is made smaller there.
- **The send queue has two lines:** files one after the other, and everything else. A text never waits behind a video.
- **Camera, saving, forwarding:** *Record a video* (camera + microphone permission, at most 120 s) uses the same squeeze
  and checks. The video player has a Save to phone button (gallery; hidden where `nosave`). A video or document is
  **forwarded by the phone**, not by the server (`forward` copies only text, pictures and voice): it takes the file from
  its own copy (downloading and checking `sha256` if needed, opening a sealed one) and sends it again through the queue to
  each chat, sealed where the chat is sealed. In a **plain** chat a forwarded video or document is not marked "Forwarded"
  (the `video` / `doc` calls have no `fwd` field); in a sealed chat it is.

#### Recording a voice message (the phone)

- **Tap** the microphone: recording starts with its bar (delete · time and live waveform · *listen* · send).
- **Hold** it (after 0.22 s): it records while held, the text box gives way to a hold bar with the time and
  "‹ Slide to cancel". Let go = send; slide left more than 90 pt = throw it away; slide up more than 80 pt = lock (the
  same recording goes on in the tap bar). A buzz on starting and on locking.
- **Listen first:** *listen* in the tap bar stops the recording and keeps the file: a bar with delete · play / pause with
  the waveform going along (drag to go elsewhere) · send. Sending or deleting removes the file; leaving the chat does too.
- The length is capped at `config.chat.voiceMax` (the recording is sent at the limit).

### 8.18 Disappearing messages and view-once photos

**Disappearing messages.** `chat-timer { room, seconds, opId? }` → `{ timer }`. `room` is `pm:<uid>` or `g:<id>`;
`seconds` is 0 (off), 86400, 604800 or 7776000. Either person of an accepted private chat may set it; in a group only its
admins; channels and the other chats don't have it.
- `PmRel.timer` and `Group.timer` carry the current value (seconds).
- Every new message then has `exp` (ms). Messages already sent keep what they had. At `exp` the server erases the text,
  sealed bytes, files, reactions, pin and earlier versions, and sends the message as `deleted`. **The app must not wait
  for that**: it stops showing the message at `exp` and erases its own copy, offline too.
- **Lines about a group or channel** come the same way, in `sys: { k, uid?, what?, off? }` (`by` = who did it): `created`, `name`
  (`what`), `photo` (`off`: removed), `about`; `joined`, `link`, `invited` (`uid`: who invited), `left`; `accepted`, `added`,
  `removed` (`uid`: the person); `admin` (`uid`, `off`). Who gets them (`apps/api/src/chat/line-rules.ts`): those about people
  only the members, and only the admins and that person where members can't see each other (`contact` off); `admin` only that
  person; the team all. Never someone reading before joining. A channel has none about people. No notification, not unread.
- **Invitations** (`apps/api/src/chat/invites.ts`): `room-member { action: 'invite' }` writes a message with `invite: { id, name, kind,
  gradient? }` into the private chat of the two (the help chat when the team invites), by who invites; it is unread and
  notifies like any message. Plain also in an encrypted chat (the server wrote it). Draw a card: picture, name, what it is, and
  what can be done now, read from the room in `groups`: `invited` → Join / Follow, `member` → open it, not there → no longer
  works. `text` is for older apps. It can't be edited or forwarded. The two have no accepted private chat → no message, only a
  push `{ kind: 'invite', room: 'g:<id>' }` (at most 20 such people a minute per inviter). Invited again within the hour: the
  first message counts again, no second one.
  They are apart from `note` because app 1.0.6 words every `note` it doesn't know as the disappearing messages being turned off.
- A change adds a line to the chat: a message with `note: { k: 'timer', s }` (`by` = who did it). Show it in the app's own
  words; `text` is only for older apps. It is never unread, sends no push, and can't be edited, pinned or forwarded.

**View once.** Only in end-to-end encrypted chats, one photo per message: `send { cipher, file, once: true }` with a `file`
of kind `image`. In the envelope the photo is `once` (not `image`), its caption is `once.text`, and the envelope's `text`
tells older apps to update.
- The message has `once: { by: [uid…], over? }`: who opened it, and whether nobody can any more.
- `once-open { id, opId }` → `{}` when the photo is opened. Always use the opId `once-<message id>`: when the answer is lost,
  the same call can be repeated. **403**: the sender or someone outside the chat; **410**: already opened, or over.
- Download and decrypt first, in memory; call `once-open`; show the photo; then throw the key away.
- The file is deleted once everyone has opened it, or after 14 days.
- It can't be edited, pinned or forwarded.

### 8.19 Polls

A poll is a message: `text` is the question (so older apps, notifications and quotes need nothing new) and `poll` the rest:
`poll: { options?: string[], multi?: true, votes: { [uid]: "1" | "0,2" } }` (0 = the first answer).
- **Send**: `send { room | pmTo, text, poll: { options, multi? } }`. Question ≤ 250 characters, 2–12 answers of ≤ 100, no two the
  same. Private chats, groups and channels, by whoever may post there; the lounge and match rooms by the team; not the help chat.
- **Vote**: `poll-vote { id, choice: [1], opId? }` → `{}`. Always the whole choice; `[]` takes the vote back. More than one answer only
  with `multi`. Every member of the chat may vote, readers of a channel too. **404**: the poll is gone, or not theirs to see.
- The message then comes again (`msg` event, `sync`) with every vote. Votes made in the same moment (400 ms) come as one event.
- Everyone in the chat can see who voted for what: say so where a poll is made.
- It can't be edited or forwarded, and a poll isn't closed: delete it.

**Encrypted chats.** `send { cipher, poll: { multi? } }`; the envelope's `text` is the question and it has
`poll: { options, multi?, key }`, where `key` is 32 new bytes in base64. `poll.options` is then absent from the server's message.
- A vote is `poll-vote { id, sealed }`: base64 of `nonce (12) ‖ ciphertext ‖ tag (16)`, AES-256-GCM with that `key`, over the JSON
  `{ m: <message id>, u: <my uid>, c: "0,2" }`. Taking it back is `choice: []`.
- Ignore a vote that doesn't open, or whose `m` / `u` aren't this message and that member.
- The server knows who voted, not for what.

### 8.20 A location, a contact

Both are messages with a card. `text` is made by the server for older apps; the app draws the card instead of it.
They can't be edited or forwarded.

- **Location**: `send { room | pmTo, text: "", loc: { lat, lng, acc?, name? } }` → the message has `loc`. Where the author is, or any
  place they put the pin on or searched for (then without `acc`); never live. `acc` in metres, `name` ≤ 100 characters (the message rules hold for it). Rounded to about a metre. Private chats, and groups
  and channels only their members can read (`preview: false`): **403** elsewhere. A tap opens
  the place on a map in the app, and from there the phone's maps.
- **Its map**: `config.maps` = `{ url, credit, zoom }`, or `null`: no maps (draw a pin and the name). `url` has `{z}`, `{x}`, `{y}` and maybe `{r}`
  (`@2x` on a sharp screen); square pictures of 256 points, Web Mercator. The app loads them itself and keeps them (7 days at least), only
  what is on the screen, says its own name (`User-Agent`), and always shows `credit` on the map. Set with `MAP_TILES_URL`, `MAP_TILES_CREDIT`,
  `MAP_TILES_ZOOM`; without them OpenStreetMap's own servers, which promise nothing to a busy app.
- **Contact**: `send { room | pmTo, text: "", contact: { uid } }` → `contact: { uid }`. Someone on TalkBie: myself, or someone I have an accepted chat
  with (**404** otherwise). Never a phone number. Private chats, groups and channels. Their name and picture come from `profiles`.
- **Encrypted chats**: `loc` and `contact` are in the envelope, with the same shape, and not in the `send` call: the server doesn't know.
  Check them after opening (numbers in range, a member id of 24 hex characters).

### 8.21 Group calls

A voice or video call inside a group (not a channel), for anyone who may write there. Every phone is linked to every other one with WebRTC,
so sound and picture are encrypted from phone to phone; the server only keeps who is in and passes the details on. At most **8 people** and
**4 cameras**. One call at a time per group, and per person (one-to-one calls count).

`GroupCall { id, room, kind, by, at, status: live|ended, people: [{ uid, sid, cam, mic }], since?, duration?, invited?, ringing? }`. A `sid` is one visit: it is given on
the way in and sent with every action. Someone who comes back has a new `sid`, which means a new link.

| Action | → | Notes |
|---|---|---|
| `gcall-start { room, kind }` | `{ call, sid, iceServers, profiles }` | goes into the call that is on, if there is one |
| `gcall-join { id, video? }` | the same | **409** full, or I'm in another call; the camera stays off when 4 are on |
| `gcall-signal { id, sid, to, toSid, sdp?, sdpType?, candidates? }` | `{ sent }` | to one person; `false`: that visit is over |
| `gcall-set { id, sid, cam?, mic? }` | `{ call }` | **409**: 4 cameras are on |
| `gcall-beat { id, sid }` | `{ gone, call? }` | every 20 s; silent for 60 s = taken out |
| `gcall-leave { id, sid, stay? }` | `{}` | who started the call (`by`) ends it for everybody; anyone else only leaves, and the last one out ends it. `stay: true`: nobody hung up (no connection, alone too long), so the call goes on even without who started it |
| `gcall-add { id, sid, uids }` | `{ call, busy }` | only a call without a group (below) |
| `gcall-decline { id }` | `{}` | only a call without a group: I don't come |
| `gcall-get { id }` | `{ call, profiles }` | opened from the push |

- **Events:** `gcall { call, ring?, profiles }` on every change: replace what is held, drop the links to visits no longer in `people`.
  `gcallSignal { id, from, sid, toSid, … }`: ignore one meant for an older visit of mine. `hello.gcalls` = the calls that are on in my groups.
- **Who offers:** the newcomer, to everybody there. Two offers that cross: the lower member id keeps its own. A failed link is always built
  again from zero, so an offer always means a new link.
- **Ringing:** only when it starts, in groups of up to 32 people, not for those who muted the group or are blocked. Same push as other
  calls (`kind: call`) with `from: g:<id>`. Bigger groups see the bar in the chat.
- **In the chat:** one message with `note { k: "call", id, kind, s, live?, n? }`: `live` while it is on (offer Join), then `s` = seconds talked and
  `n` = how many took part. Its date never changes.
- **History:** `calls` also answers `groups`; `calls-delete` takes their ids too.

**Without a group: adding people to a one-to-one call** (2027-01-02)

- `call-add { id, uids, cam?, mic? }` → `{ call, sid, busy, iceServers, profiles }`: our one-to-one call becomes a `GroupCall` with `invited` (everybody
  asked into it) and `ringing: [{ uid, by }]` (whose phone rings now, and who asked them). `since` goes on from the first call, `by` is who started that one.
  `room` is a name of its own (`g:call-…`), not a room: name the call by its people. There is no line in any chat about it.
- **The other phone** gets `callMoved { id, to }` and calls `gcall-join { id: to }`; as the newcomer it makes the offers. Both keep the old link sounding
  until the new one stands. Missed the event: `call-get` answers `moved`. Both apps must have said `adds: true` (in `call-start` / `call-answer`), else **409**.
- **Who can be added:** my own contacts (**403**), not in another call (they come back in `busy`; **409** when that is everybody), 8 people in all, those
  who ring counted. Anyone in the call may add, with `gcall-add`.
- **Ringing:** `gcall { ring: true }` and a call push with `from: g:call-…`, 45 s. No answer: a missed-call push that opens the private chat with who
  asked. Declining or no answer takes them out of `ringing`.
- **Who may see it or come in:** only `invited`. They can come in (again) as long as it is on: it is in `hello.gcalls`.
- **End:** as above, and also when one person is left and no phone rings.
- **History:** one entry in `groups` with `invited`; the one-to-one call it came from is left out of `calls`. The private chat keeps its line.
- No screen sharing in a call of several people, so nobody can be added while a screen is shared.

### 8.22 GIFs (KLIPY)

- **On or off**: `config.gifs` is `{ key }` when the server has a `KLIPY_KEY`, else `null` (no GIF tab). They follow the photos' permission.
- **Finding one**: the phone asks KLIPY itself (`https://api.klipy.com/api/v1/{key}/gifs/trending` and `/gifs/search?q=`); its rules forbid going
  through our server, keeping copies, changing the order or mixing in other GIFs. The box says "Search KLIPY" and the tray "Powered by KLIPY".
  Sent along: the words, the page, the language, a strict content filter. Not sent: `customer_id`, and the optional "shared" call.
- **Sending**: `send { room | pmTo, text: "", gif: { url, w, h, title? } }` → the message has `gif` and `text: "GIF"` for older apps. **400** when `url` isn't
  `https://static*.klipy.com/…` (any other address would show a stranger's server who looks at it). Not editable; can be forwarded and saved.
- **Encrypted chats**: `gif` is in the envelope, with the same shape. Check the address after opening it too.
- **Privacy**: a GIF loads from KLIPY, so KLIPY sees the internet address of each phone that shows it.

### 8.23 Translation of a message (Google)

- **On or off**: `config.translate` is `{ langs: [{ code, name }] }` when the server has a `GOOGLE_TRANSLATE_KEY`, else `null`. The languages are the ones to
  translate **into**, named in the asked language.
- **`translate`** `{ id, to, locale }` → `{ ok, text, from, name }`: the text of message `id` in language `to`; `from` / `name`: the language Google recognised.
  When `from` is `to`, say that the message is already in that language.
- **Only in open rooms**: the lounge, match rooms, channels and groups without end-to-end encryption, for someone who may read the room. Private chats, the
  help chat and encrypted messages are refused (403): there **the phone translates by itself** (Apple's translation on iOS 18 and later, ML Kit on Android).
- **What Google gets**: the text and the language wanted. Not who wrote it, who asks, or where.
- **Kept**: each answer 30 days, encrypted with the room's key, for everyone who asks the same; deleted with its message. An edited message is asked again.
- **Limits**: 30 a minute per person; `TRANSLATE_MONTHLY_CHARS` characters a month for all (500,000, what Google gives free; 0 = no limit).
- **A whole chat by itself**: a switch in the app, per chat, kept on the phone; the server has no part in it. The app asks for each message once, when it comes on
  the screen; after a 429 or without network it waits 30 seconds, four times at most, then until the chat is opened again.
- **The app must say it is Google Translate** (Google's rule): "Translated from Kirundi by Google Translate" under the text. The store description or the help
  must say so too, with a link to https://cloud.google.com/translate.

## 9. Files: pictures, voice messages, avatars, stickers

| What | URL | Public? |
|---|---|---|
| Chat pictures | `image.url` → `/api/chat-images/file/<name>.webp` (may be relative: prefix the server origin) | **No** — send `Authorization` header. Checked per room (help chat: member + team; private chat: its two members; lounge/groups: the room's media rule). |
| Voice messages | `voice.url` → `/api/chat-voice/file/<name>` | **No** — same rule |
| Videos, documents | `video.url`, `doc.url` → `/api/chat-attachments/file/<name>` | **No** — same rule |
| Encrypted files, encrypted story files | `file.url`, story `file.url` → `/api/chat-files/…`, `/api/story-files/…` | Signed-in accounts (useless without the key); check `sha256` |
| Avatars, room photos, team stickers, wallpapers | `avatarUrl`, `photo`, `stickers[].url`, `wallpapers[].url` | Yes |
| Personal stickers | `/api/member-stickers/file/<name>` | Only the owner (send the header) |
| Group link preview picture | `/brand/room/<id>` (600 px JPEG; public rooms, or `?t=<inviteToken>`) | Public room only |

App tips (the website does the same): show `image.thumb` blurred immediately, then download on tap / automatically on
Wi-Fi with a progress ring (`image.size` gives "⬇ 240 KB"); keep files in a disk cache; for voice show the waveform from
`peaks` and the length before downloading. `locked` → show a padlock card with the reason (`signin`: "Sign in to see",
`group`: "Join to see", `team`/`none`). `nosave` → no Save button and block long-press save. `expired` → "Photo expired".

Media clean-up: if Chat settings → "Delete pictures and voice messages after N days" is on, old files are deleted and
their messages get `expired`.

---

## 10. Message rules (checked before sending)

The server refuses (400) — the app should check first for instant feedback (same order as `checkMessage` in
`engine.ts`). **Staff skip everything except length.**

| Rule | Detected | Error key |
|---|---|---|
| Too long | > Chat settings max length (default 400) | `chat.err.tooLong` |
| Muted | — | `rule.muted` |
| Slow mode | shared rooms, members only | `rule.slow` (`{s}` seconds) |
| Links | `http(s)://`, `www.`, `t.me/`, `wa.me/`, `name.com/.net/.org/.io/.bet/.xyz/.me/.co/.ly/.app/.link/.site/.online/.info/.biz/.tv/.gg` | **Allowed in an accepted private chat**, and in a group or channel for its admins, or for everyone when `Group.links` is `everyone` (since 2027-01-02). Else `rule.linksAdmins` (a group) or `rule.noLinks`. To a known dangerous site: `rule.unsafeLink`, from anyone (`chat/link-safety.ts`). Where allowed, the links are taken out, then the rules below check the rest (`wa.me/<number>` still counts as a phone number). Sealed chats: only the phone can check. Same examples for both sides: `apps/mobile/test/fixtures/link_rules.json` |
| Promo codes | "promo code", "bonus code", "ref link", "use my code", "code:"… with no exception since 2026-12-30 | `rule.codes` |
| Emails | `x@y.z` | `rule.emails` |
| Phone numbers | ≥ 8 digits in a number-like run | `rule.phones` |
| Scams | "fixed match", "sure odds/win/tips", "guaranteed win", "VIP tips", "send me money", "mobile money", "inbox me", "DM me", "WhatsApp me", "Telegram me" | `rule.scams` |
| Banned words | site list + the group's own list; case, spaces, punctuation and l33t (`1d10t`) ignored | `rule.language` / `rooms.err.blockedWord` |
| Shouting | ≥ 12 letters and > 70 % capitals | `rule.caps` |
| Spam | the same character 10+ times | `rule.spam` |
| Repeat (app only) | same text again within 2 min in a shared room | `rule.repeat` |

The same checks apply to names, private-chat notes, room names/descriptions/rules, questions and text answers.

---

## 11. All limits and numbers

| Thing | Limit |
|---|---|
| Message length | Chat settings `maxLength` (50–2000, default 400); raw text cut at 5000 before the check |
| Slow mode | Chat settings `slowModeSeconds` (0–120, default 0) — shared rooms, members only |
| Album | 10 photos, within 3 min, same room = one post for slow mode |
| Picture upload | 10 MB; stored ≤ 1600 px WebP. Editor output (website): JPEG ≤ 2560 px |
| Voice | 4 MB; 0.5 s – `voiceMaxSeconds` (10–600, default 120) |
| Avatar / room photo | 5 MB → 512 px |
| Personal stickers | 60 per account; 5 MB in → 512 px ≤ 100 KB |
| Forward | 5 chats per forward |
| Translation by the server | 30 / min per person; 500,000 characters / month for all (`TRANSLATE_MONTHLY_CHARS`) |
| Private chats | 10 pending requests, 20 requests / 24 h, 7 days before asking again after a decline, note 140 chars |
| People search | ≥ 2 chars, 20 results |
| Username | 2–24 chars, unique (case-insensitive), not a team name |
| Password | ≥ 8 chars; 8 failed logins → 10 min lock |
| Session | 30 days |
| Forgot password | 3 / email / day; pending 7 days; 48 h to finish after approval |
| Page size | 40 messages (hello per room, history page) |
| Hello coverage | lounge + every board match room; 40 private chats; 30 groups |
| Rooms owned | role `maxRooms` (0–100, default 3) |
| Room | name 2–60, description 300, rules 1000, 8 questions, 100 blocked words |
| Receipts | 50 items per call |
| Profiles | 200 ids per call |
| Presence | keep-alive ≤ 60 s; dropped after 150 s silent; stream ping 20 s |

---

## 12. Client-side features of the website to rebuild in the app

These live only in the browser (`engine.ts`), the server knows nothing about them. Store choices on the device.

| Feature | Website behaviour | Storage key (web) |
|---|---|---|
| **8 chat themes** | TalkBie (**Navy** in the app; its colours are the back office's), WhatsApp, WhatsApp Dark, Telegram, iMessage, Messenger, Discord, Signal. Names/descriptions: `theme.<id>.name` / `.desc`. **In the app** under other names (`app.chatTheme.*`, CHAT-MOBILE-SCREENS F7) | `ps_chat_theme` |
| **Bubble shapes** | theme, classic, curl, pill, card, outline, comic, leaf (not for Discord) | `ps_bubble` |
| **Wallpaper** | theme · plain · team wallpapers (cover photo or tiled pattern) + **darkness slider 0–80 %** per wallpaper | `ps_wall`, `ps_wall_dim` |
| **Chat font** | theme · system · Inter · Poppins · Fredoka · Oswald · Exo 2 · Merriweather · Playfair Display · Space Mono · Patrick Hand · Atkinson Hyperlegible | `ps_font` |
| Theme picker | 4 steps: Theme → Bubbles → Wallpaper → Font, live preview cards | — |
| Room list | Tabs **All / Matches / Live / Upcoming** with unread badge on Matches; order: help chat, lounge, (live matches first in Matches), then newest activity; FLIP animation when rows move | — |
| Chat list preview | last message (`You: …`, `Ana: …`), 📷/🎤, typing…, latest reaction ("Ana reacted ⚽ to …"), ticks on my last message, unread count, live score tag | — |
| Search mode | Chats section (name match highlighted) + People section; Cancel/Escape/Back leaves; scrolling hides the keyboard | — |
| Conversation | day separators, "new messages" divider, jump-to-bottom button, skeleton rows while loading, scroll up = `history` | — |
| Message menu | long-press / right-click: message lifts, 8 reactions and a + (any emoji) above, actions below: Reply · Copy · Save (media) · Forward · Report · Mute user (staff) · Delete | — |
| Swipe to reply | swipe a bubble → reply bar with quoted text / thumbnail / voice length | — |
| Photo picker & editor | several photos (album), crop (free / square / 4:3 / 16:9), rotate, flip, draw (6 colours, 2 sizes), stickers (team + personal, move/resize/delete, "+" makes a sticker from a picture), zoom, undo, reset, caption, remove a photo from the set | — |
| Picture viewer | grows from the bubble's exact spot to full screen; tap / ✕ / Escape / drag down closes it back into the bubble; Save button (hidden and long-press blocked when `nosave`). No pinch-zoom on the website yet — add it in the app | — |
| Voice recorder | tap mic, waveform while recording, send or throw away, small start/stop sounds; playback chains to the next voice message | — |
| Upload progress | ring with ✕ to cancel while sending a picture / voice | — |
| Match events | goals/cards as special rows (⚽ 🟨 🟥, minute, scorer, assist, score, "goal cancelled") — not counted as unread | — |
| Match header | score pill with live dot and minute, "FT", or kick-off time | — |
| Pinned bar | house rules link; in a group: its rules | — |
| House rules sheet | rules from Chat settings with icons (age, heart, nolink, shield, tag, clock, ball); 18+ acceptance → `rules` | — |
| Sign-in prompt | offered once each time the chat opens signed out; "Continue as guest" | — |
| Confirm dialog | themed "Are you sure?" for leave / block / delete room | — |
| Unread counts | from a per-room "last seen message time" kept on the device | — |
| Toasts | every error message from the server; success toasts (`chat.copied`, `chat.reportedToast`…) | — |

Unread: the website keeps `lastSeen[room]` (time of the newest message seen) on the device; unread = messages from
others newer than that, match events excluded. Send `receipt read` for one-to-one chats and groups when they are on screen.

---

## 13. Screens: what each one needs

| # | Screen | Data | Actions |
|---|---|---|---|
| 1 | **Splash / connect** | stream `hello`, `GET /chat-api/config` | reconnect logic |
| 2 | **Sign in** | — | `login` |
| 3 | **Create account** (name, email, password, avatar gradient picker / photo) | random gradient (`randomGradient()` logic) | `signup`, then `avatar` |
| 4 | **Forgot password** → waiting → new password | stored `{id, token}` | `forgot`, `reset-status`, `reset` |
| 5 | **House rules gate** | `config.rules`, `hello.rulesAccepted` | `rules` |
| 6 | **Chat list** with tabs + search + notification card | `hello`, `peersDelta`, `msg`, `pm`, `groups`, `matches`, `receipt` | `presence {room:null}` |
| 7 | **Search** (chats + people) | local rooms + `people` | `people`, `chat-request` |
| 8 | **Conversation** (all room kinds) | messages, profiles, peers, receipts, group / match header | `send`, `image`, `voice`, `react`, `remove`, `report`, `forward`, `history`, `presence`, `receipt` |
| 9 | **Message menu / reactions** | message | `react`, `remove`, `report`, `forward`, `mute` (staff) |
| 10 | **Reply bar & composer** (text, emoji, attach, mic, slow-mode countdown) | `config.chat` limits, `perms`, room media rule | `send` |
| 11 | **Photo editor & album** | team + personal stickers | `image` (×N with `batch`), `stickers`, `sticker`, `sticker-remove` |
| 12 | **Voice recorder** | `voiceMax` | `voice` |
| 13 | **Picture viewer** | image url + auth header | save to gallery unless `nosave` |
| 14 | **Forward picker** (≤ 5, searchable) | rooms I can post in | `forward` |
| 15 | **Person card** (avatar, name, badge, online / last seen, request / accept / decline / cancel / block / unblock, open chat) | `profiles`, `pms`, peers | `chat-request`, `chat-respond` |
| 16 | **Requests inbox** (incoming / outgoing / blocked) | `pms` | `chat-respond` |
| 17 | **Group info** (photo, name, description, rules, members with roles, mute notifications, leave, invite link share) | `room-info`, `GroupView` | `group-leave`, `push-prefs mute` |
| 18 | **Join a group** (rules + questions) | `GroupView.questions` | `group-join`, `group-answers` |
| 19 | **Create / edit group or channel** (settings, questions editor, blocked words, photo/colour) | `GroupView`, `ROOM_COLORS` | `room-create`, `room-update`, `room-photo`, `room-color` |
| 20 | **Members & requests** (accept, decline, remove, make admin, invite people, invite link copy/reset/off) | `room-members` | `room-member`, `room-invite`, `people {room}` |
| 21 | **Archive / delete room** (owner) | — | `room-remove` |
| 22 | **Account** (name, photo, gradient, who can message me, notifications on/off, show text, sign out) | `hello.me`, `push-prefs` | `profile`, `avatar`, `pm-policy`, `push-*`, `logout` |
| 23 | **Appearance** (theme → bubbles → wallpaper + darkness → font) | `config.wallpapers`, theme values | local only |
| 24 | **Match room extras** (score header, events, "Match stats") | `matches` event, `/match-api/detail` | — |
| 25 | **Help chat** (member ↔ team, "partner" tag, agent last seen) | `myDm`, `agent` | `send {dmTo: me}`, images always allowed |
| 26 | **Team inbox** (staff app, optional) | `threads`, `thread` event, `reports` | `thread`, `send {dmTo}`, `mute`, `remove` |
| 27 | **Deep links** | `/<lang>/chat/...` (§4), `join-<token>` | `join-link` |
| 28 | **Offline / unavailable state** | no `hello` | retry |

---

## 14. Settings the team controls (back office) that change the app

| Back office | Field | Effect in the app |
|---|---|---|
| Chat settings | `slowModeSeconds`, `maxLength`, `voiceMaxSeconds` | composer limits |
| Chat settings | `mediaRetentionDays` | old media become `expired` |
| Chat settings | `rules[]` (icon, title, body per language) | house rules gate |
| Chat settings | `bannedWords[]` | pre-check |
| Chat settings → Private chats | `pictures` (off by default), `voice` (on), `forward` (on) | attach / mic / forward in `pm:` chats |
| Chat settings → Lounge | name, subtitle, description, chat title (per language), `postBy` everyone/team, `mediaView`, `mediaSave` | lounge row/header, composer hidden for members when team-only, media lock |
| Chat theme page | colours, pattern and bubbles of the app's Navy theme (`src/chat/theme.ts`) | `theme` in the configuration; seen when the app opens or comes back on screen |
| Member roles | rights per role (§5.2) | buttons shown / hidden |
| Groups & channels | everything in §5.4, auto-add, order | room list |
| Stickers, Wallpapers | team stickers, wallpapers (+ default darkness) | photo editor, appearance |
| Members | mute (with end), ban, role, delete | `mod`, `access`, `rolesChanged` events |
| Translations | every text | `strings` |
| Site settings | `agentName`, site name | help chat title |

---

## 15. Ideas to make people choose our chat over WhatsApp / Telegram

WhatsApp and Telegram are general. Our edge: **we are where the match is**. Every idea below is marked
**[app]** = app only, **[server]** = needs backend work.

### A. Things only a chat beside the match can do (our moat)

1. **Live Activities / ongoing notification for a followed match** [app + server] — score and minute on the iPhone lock
   screen / Dynamic Island and an Android ongoing notification, updated from the `matches` stream; one tap opens the
   match room. Neither WhatsApp nor Telegram has this.
2. **Follow a match** [server] — a bell on a match room: notifications for goals/red cards (`ev` messages already exist)
   and for replies, without the room's chatter. Today match rooms never notify except replies.
3. **Match room "pulse"** [app] — a live bar above the conversation: messages per minute, top reactions, "🔥 the room is
   exploding" after a goal. Make the goal moment feel like a stadium: confetti / haptic burst when an `ev` goal arrives.
4. **Prediction polls per match** [server] — "Who wins?" 1 / X / 2 with live percentages, closes at kick-off, result
   shown at full time, a streak counter on the profile. Fun and sticky, and safer than "tips".
5. (dropped: no betting in the app) **Bet slip card** [server] — share a slip as a rich card (teams, market, odds from the board, partner logo +
   promo code button) instead of a screenshot. Fits the rules: the promo code is the partner's own.
6. (dropped: no betting in the app) **One-tap partner promo card** [app] — the partner's code with copy button and sign-up link pinned in the help chat
   and match rooms (data already in `partners`).
7. (dropped: no betting in the app) **Odds-move alerts in the match room** [server] — "Home odds 2.10 → 1.85" as a system row, like goal events.
8. **Reputation & badges** [server] — badges for accurate predictions, helpful answers, years in the club; shown like
   role badges (`Profile.badge` already exists). Group question badges already work.
9. **Watch-party voice rooms** [server] — audio-only room during a live match (WebRTC / LiveKit), "join the commentary".
10. **Responsible-gambling tools built in** [app + server] — quiet hours, "take a break" that mutes betting-related
    rooms for 24 h / 7 days, helpline in the account screen. Builds trust (and helps with app-store review).

### B. Messaging features people expect (WhatsApp/Telegram parity)

| Feature | Today | Needs |
|---|---|---|
| Edit a sent message (with "edited") | ✗ | [server] `edit` action, `editedAt` field, 15-min window |
| Delete for everyone vs for me | soft delete for everyone only | [app] local "delete for me" (done 2026-12-15: this phone only, at once; for everyone waits for the server) |
| Pin messages in a group / help chat | ✗ (only room rules are pinned) | [server] `pinned` on room |
| More reactions (any emoji) | done (2026-12-30) | `react` takes any one emoji |
| Sticker messages (send a sticker alone) | stickers only inside the photo editor | [server] `sticker` message kind |
| GIFs | ✗ | done, from KLIPY (§8.22) |
| Mentions `@name` with notification | ✗ | [server] parse mentions in `send`, notify like a reply |
| Threads / topics in big groups | ✗ | [server] |
| Message search | ✗ (texts are encrypted) | [app] search **downloaded** messages on device; or [server] a separate search index |
| Saved messages / bookmarks | ✗ | [app] local, or [server] |
| Drafts per chat | ✗ | [app] |
| Scheduled messages | ✗ | [server] |
| Mute any chat (not only groups) for 8 h / 1 week / forever | groups only, no duration | [server] extend `push-prefs` |
| Archive / pin chats in the list, chat folders | ✗ | [app] (local) |
| Last-seen privacy, read-receipts off | ✓ | `privacy` (§8), `LastSeenView` |
| Block from any message / person card | private chats only | [server] global block list |
| Link previews | where links may be sent (§10) | `link-preview` |
| Video messages / files | ✗ | [server] new upload kinds |
| Multi-device sessions list | ✗ | [server] |
| Offline send queue | ✗ | [app] queue with `clientId`, retry on reconnect |
| Translate a message | done, one at a time or a whole chat by itself (§8.23) | |

### C. App quality that makes it feel better than the rest

- **Instant start**: cache the last `hello` on disk, draw it immediately, then refresh.
- **Optimistic everything**: messages, reactions, joins appear at once; roll back and say why on error.
- **Haptics**: light tick on reaction, success on send, heavy on goal events.
- **Spring motion** like the website (`Spring`, `LiquidPill`): message lift menu, sliding pill on tabs.
- **Accessibility**: Dynamic Type, VoiceOver labels (the web strings already have `...Aria` keys), reduced motion.
- **Smart media**: auto-download on Wi-Fi only, data-saver mode, blurred thumbnails first.
- **Home-screen widgets**: live score of followed matches + unread count.
- **Share extension**: share a photo from the gallery into a chat.
- **Deep links / universal links** for every room URL in §4 and invite links (with the group link preview already
  served by `/brand/room/<id>`).

---

## 16. Checklist before release

- [ ] Sign-in with `x-oc-client: app`; token in Keychain / Keystore; `Authorization: JWT …` everywhere (actions, stream, file downloads); `refresh` before `exp`.
- [ ] `GET /chat-api/config` on start / language change; texts never hard-coded in the app (all from `strings`, like the website).
- [ ] Native push registered (`push-subscribe { native }`), unregistered before `logout`, tap opens `data.room`; Android channel `messages`.
- [ ] `presence` on foreground/background/room change + every 60 s; `room: null` in background; stream closed in background.
- [ ] Optimistic messages with `clientId`; replaced by the `msg` event; removed on error with the server's message.
- [ ] Stored ↔ app room ids converted (§4) — test help chat from both sides and private chats from both sides.
- [ ] House-rules gate before first post / reaction / request / join.
- [ ] Slow-mode countdown on the send button; album `batch` for multi-photo sends.
- [ ] Locked / no-save / expired media handled; downloads send the auth header.
- [ ] `rolesChanged` → reconnect; `access` → composer disabled; `groups` → refetch with `have`.
- [ ] RTL languages (the website supports `dir: rtl`).
- [ ] Message rules pre-check (§10) matches the server.
- [ ] iOS voice recording in AAC (`audio/mp4`), Android in Opus/WebM or AAC.
- [ ] House rules shown once at sign-up (no age limit in the chat).
