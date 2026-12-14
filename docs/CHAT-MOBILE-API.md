# OddsClub Chat — complete function reference for the mobile app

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
| Test accounts | Not in production: `pnpm seed:test` (again = reset; `--remove` deletes them) makes `ana@oddsclub.test` (has the role "Test: creator"), `ben@…`, `cleo@…` (anyone may message her), all with password `oddsclub-test-1`, rules accepted, Ana ↔ Ben already chatting; and `team@oddsclub.test` as moderator when a team account exists. Listed on `/docs` too. |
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
  "siteName": "OddsClub", "agentName": "Ana" | null,
  "chat": {
    "slowSeconds", "voiceMax", "maxLength", "bannedWords": string[],
    "rules": [{ "icon", "title", "body" }],                       // house rules, already in this language
    "loungeTeamOnly", "loungeMedia": { "view", "save" },
    "pmPictures", "pmVoice", "pmForward"
  },
  "strings": { "chat.title": "…", … },                            // every UI text in this language (≈ 850 keys)
  "stickers": [{ "name", "url" }],                                 // team stickers (photo editor)
  "wallpapers": [{ "id", "name", "url", "mode": "cover" | "tile", "dim" }],
  "matches": [ … ],                                                // the board's matches, as on the website
  "theme": { "--c-accent": "#7CC242", … },                         // the OddsClub theme's values (every field)
  "push": { "web": "<VAPID key>" | null, "native": ["expo" | "fcm" | "apns"] }
}
```

### Answers and errors

```jsonc
// success
{ "ok": true, /* action-specific fields */ }
// failure (HTTP status ≠ 200)
{ "error": "Slow mode: wait 4 s" }   // already translated: show it as a toast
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
| `kind` | `group` · `channel` | channel: only the owner, co-admins and the team post; members read & react |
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
  reactions: Record<'goal' | 'fire' | 'laugh' | 'clap' | 'wow', Record<string /*uid*/, true>>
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
  badges?: Record<string /*uid*/, string[]>      // answers shown as badges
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
| `me` | `{ name, email, pmPolicy? }` \| null | My account (`pmPolicy`: members only) |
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
| `peers` | Peer[] | Everyone connected right now (online / room / typing) |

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

**Forgot password (no email — the team approves in the back office):**

| Action | Body | → | Notes |
|---|---|---|---|
| `forgot` | `{ email, note? }` | `{ id, token }` | **Store `{id, token, email}` on the device** — only this device can finish. 3 requests/email/day. Same answer whether the email exists or not. |
| `reset-status` | `{ id, token }` | `{ status, email }` | `pending` · `approved` · `denied` · `done` · `expired`. Poll it / check on app start. Pending lasts 7 days; after approval 48 h to finish. |
| `reset` | `{ id, token, password }` | `{ name }` + cookie · app: `{ name, token, exp }` | Only when `approved`. Unlocks and signs in. |

### 8.2 Messages

| Action | Body | → | Notes |
|---|---|---|---|
| `send` | `{ text, room? \| dmTo? \| pmTo?, reply?: { id }, clientId? }` | `{ id }` | Target per §4. `text` trimmed, ≤ settings max length. `clientId`: your optimistic id (≤ 40 chars), echoed in the `msg` event. The quote is always rebuilt from the stored message. |
| `image` (multipart) | `file`, `text?`, `room`/`dmTo`/`pmTo`, `clientId?`, `reply?` (JSON string `{"id":"…"}`), `batch?` | `{ id }` | ≤ 10 MB → WebP ≤ 1600 px + ~1 KB blurred `thumb`. `batch` (4–40 chars `[\w-]`): photos picked together = one album: photos 2–10 within 3 min skip slow mode. |
| `voice` (multipart) | `file`, `duration` (s), `peaks` (JSON array 0–100, ≤ 64), `room`/`dmTo`/`pmTo`, `clientId?`, `reply?` | `{ id }` | `audio/webm` · `ogg` · `mp4` · `x-m4a` · `aac` · `mpeg`; ≤ 4 MB; 0.5 s ≤ duration ≤ voice max (+3 s). iOS: record AAC in `.m4a` (`audio/mp4`). |
| `react` | `{ id, key, on }` | `{}` | `key` ∈ `goal ⚽ · fire 🔥 · laugh 😂 · clap 👏 · wow 😮`. **One reaction per person per message**: a new one replaces the old. `on:false` removes. |
| `remove` | `{ id }` | `{}` | Own message (member) or any (staff). Soft delete → `msg` with `deleted: true` to everyone. |
| `report` 🔒 | `{ id }` | `{}` | Members. Once per message (repeat = silent ok). Reason stored as "other". |
| `forward` | `{ id, to: string[] }` | `{ sent, failed: [{ to, error }] }` | Up to **5** targets (app ids: `lounge`, `<matchId>`, `g:<id>`, `pm:<uid>`, `support`, `sup:<uid>`). Copies text / picture / voice, marked `fwd`. Allowed if the source room allows forwarding (private chats: Chat settings; groups: room setting; team: always) and the media isn't locked / no-save. Each target is checked like a normal send. Counts once for slow mode. |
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
| `chat-request` 🔒 | `{ to, note? }` | `{ status: 'accepted' \| 'pending-out' }` | note ≤ 140 chars (rules apply). Target's policy: `request` → pending · `everyone` → opens at once · `nobody` → refused. If they had already asked me → accepted. Limits: 10 pending, 20/day, 7 days after a decline. |
| `chat-respond` 🔒 | `{ uid, action }` | `{}` | `accept` / `decline` (incoming pending) · `cancel` (my pending) · `block` (any state) · `unblock` (only who blocked). A declined request is invisible to both; a block is only visible to the blocker. |

### 8.5 Groups & channels — members

| Action | Body | → | Notes |
|---|---|---|---|
| `groups` | `{ have: string[] }` | `{ groups, gMsgs, profiles }` | Call after a `groups` event. `have`: room ids whose messages you already hold (≤ 200) — those aren't re-sent. Toast when I'm newly `invited` or my request was accepted. |
| `group-join` | `{ id, answers? }` | `{ status: 'member' \| 'requested' }` | open or invited → member; request → requested; invite-only → refused. `answers`: `{ [questionId]: answer }` (required ones). |
| `group-answers` | `{ id, answers }` | `{}` | Answer / change my answers (members & people waiting) |
| `group-leave` | `{ id }` | `{}` | Leave · cancel my request · decline an invite |
| `room-info` | `{ id }` | `{ id, name, description, rules, kind, join, createdAt, members: [{ uid, role: owner\|admin\|member, team? }], profiles }` | Group info screen, for anyone who can see the room |
| `join-link` | `{ token }` | `{ id, name }` | Join with an invite link (works for invite-only rooms). Signed out → sign in first, keep the token. |

### 8.6 Groups & channels — owners / admins

| Action | Body | → | Who |
|---|---|---|---|
| `room-create` | `{ name, description, rules, kind, join, visibility, preview, forward, gradient?, questions?, bannedWords? }` | `{ id }` | Role rights (§5.2); creator becomes owner + admin |
| `room-update` | `{ id, ...same fields }` | `{}` | Owner / admins / team. **Full replace: send every field** (missing description/rules become empty, `kind` group, `join` open, `visibility` public, `preview` false, `forward` on). `questions` / `bannedWords` are kept when not sent. Changing group ↔ channel needs the right for the new kind. |
| `room-remove` | `{ id, mode: 'delete' \| 'archive' }` | `{}` | Owner / team. delete = room, memberships, messages and its encryption key erased for good; anything else = archive (hidden, kept) |
| `room-members` | `{ id }` | `{ list: [{ uid, status, admin, owner, team?, answers }], owner, profiles, questions }` | Admins: members, requests, invites + answers |
| `room-member` | `{ id, uid, action }` | `{}` | `invite` · `accept` · `decline` · `remove` (admins) · `admin` / `unadmin` (owner / team; the person must already be a member). Inviting someone who asked to join accepts them. The owner can't be removed. |
| `room-invite` | `{ id, action: 'peek' \| 'get' \| 'reset' \| 'off' }` | `{ token \| null }` | peek = look only · get = create if missing · reset = new link (old stops) · off = no link. Link: `https://<domain>/<lang>/chat/join-<token>` |
| `room-photo` (multipart) | `id`, `file` or `remove=1` | `{ photo }` | Square-cropped 512 px |
| `room-color` | `{ id, gradient }` | `{}` | One of the room colours (strict format `linear-gradient(<deg>deg, #RRGGBB, #RRGGBB)`) |

Field rules: name 2–60 · description ≤ 300 · rules ≤ 1000 (all checked with the message rules) · questions: ≤ 8, text 2–120,
choice 2–12 unique options of ≤ 40, text answers ≤ 30 · bannedWords: ≤ 100 words of ≤ 40 chars (array, or one string
split by lines / commas). Room colours offered: `ROOM_COLORS` in `src/chat/gradient.ts` (10 gradients).

### 8.7 Notifications

| Action | Body | → | Notes |
|---|---|---|---|
| `push-subscribe` 🔒 | browser: `{ sub: { endpoint, keys: { p256dh, auth } }, locale }` · app: `{ native: { kind: 'expo' \| 'fcm' \| 'apns', token, platform: 'ios' \| 'android' }, locale }` | `{}` | Only kinds listed in `config.push.native` (else 503 `push.err.off`); a bad token → `push.err.device`. Re-send on every app start and after sign-in (the phone may have changed account; one row per phone). |
| `push-unsubscribe` | browser: `{ endpoint }` · app: `{ native: { kind, token } }` | `{}` | Turn off / sign out (before `logout`) |
| `push-prefs` 🔒 | `{}` to read · `{ preview: bool }` · `{ mute: { room: 'g:<id>', on: bool } }` | `{ preview, muted: string[] }` | `preview:false` → lock screen says only "New message". Mute: groups/channels only (≤ 200). |

Who gets notified (`src/chat/push.ts`): private chat → the other person · help chat → member writes: every team
account with notifications · team writes: the member · group/channel → its members unless muted · a **reply to you**
anywhere (also lounge/match rooms, even in a muted group) → you · lounge & match rooms otherwise → nobody. Nobody is
notified for the conversation they have on screen. One notification per conversation (`tag`), newer replaces older.
Payload sent: `{ title, body, tag, url, icon, ts, id }` (`url` = the deep link of §4). Photos: "📷 Photo", voice: "🎤 Voice message".

**On phones** the notification has `title`, `body` and `data: { room, id, url }`: `room` is the conversation as the app
names it (`support`, `pm:<id>`, `g:<id>`, `sup:<id>`, `lounge`, a match id) → open it on tap. Grouped per conversation
(APNs `thread-id` / collapse id, Android `tag`). Android channel id: **`messages`** (create it in the app). A phone the
service reports as gone is forgotten by the server.

### 8.8 Personal stickers

| Action | Body | → | Notes |
|---|---|---|---|
| `stickers` 🔒 | `{}` | `{ stickers: [{ id, url }] }` | Mine only (max 60) |
| `sticker` 🔒 (multipart) | `file` | `{ sticker: { id, url } }` | Any picture ≤ 5 MB → 512×512 transparent WebP ≤ 100 KB |
| `sticker-remove` 🔒 | `{ id }` | `{}` | Own only |

Team stickers (for everyone) come from the configuration (`GET /chat-api/config` → `stickers = [{ name, url }]`).
Stickers are **placed on a photo in the photo editor** (they are not sent as a standalone message today — see §15).

### 8.9 Team (staff) only 🛡

| Action | Body | → | Notes |
|---|---|---|---|
| `thread` | `{ uid }` | `{ list, profiles }` | Load one member's help chat (latest 40) when the staff opens it |
| `mute` | `{ uid, on }` | `{}` | Mute (no end date) / unmute a member. Bans and timed mutes are in the back office. |
| `send` with `dmTo` | `{ text, dmTo: '<memberId>' }` | `{ id }` | Answer in a help chat |
| all room admin actions | — | — | On every room |

Staff may write links, codes, contacts; never slowed. The rest of moderation (reports queue, bans, roles, settings)
is in the web back office `/admin` — not needed in the mobile app v1.

---

## 9. Files: pictures, voice messages, avatars, stickers

| What | URL | Public? |
|---|---|---|
| Chat pictures | `image.url` → `/api/chat-images/file/<name>.webp` (may be relative: prefix the server origin) | **No** — send `Authorization` header. Checked per room (help chat: member + team; private chat: its two members; lounge/groups: the room's media rule). |
| Voice messages | `voice.url` → `/api/chat-voice/file/<name>` | **No** — same rule |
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
| Links | `http(s)://`, `www.`, `t.me/`, `wa.me/`, `name.com/.net/.org/.io/.bet/.xyz/.me/.co/.ly/.app/.link/.site/.online/.info/.biz/.tv/.gg` | `rule.links` |
| Promo codes | "promo code", "bonus code", "ref link", "use my code", "code:"… unless it contains a partner's own promo code | `rule.codes` |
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
| **8 chat themes** | OddsClub (editable by the team), WhatsApp, WhatsApp Dark, Telegram, iMessage, Messenger, Discord, Signal. Names/descriptions: `theme.<id>.name` / `.desc` | `ps_chat_theme` |
| **Bubble shapes** | theme, classic, curl, pill, card, outline, comic, leaf (not for Discord) | `ps_bubble` |
| **Wallpaper** | theme · plain · team wallpapers (cover photo or tiled pattern) + **darkness slider 0–80 %** per wallpaper | `ps_wall`, `ps_wall_dim` |
| **Chat font** | theme · system · Inter · Poppins · Fredoka · Oswald · Exo 2 · Merriweather · Playfair Display · Space Mono · Patrick Hand · Atkinson Hyperlegible | `ps_font` |
| Theme picker | 4 steps: Theme → Bubbles → Wallpaper → Font, live preview cards | — |
| Room list | Tabs **All / Matches / Live / Upcoming** with unread badge on Matches; order: help chat, lounge, (live matches first in Matches), then newest activity; FLIP animation when rows move | — |
| Chat list preview | last message (`You: …`, `Ana: …`), 📷/🎤, typing…, latest reaction ("Ana reacted ⚽ to …"), ticks on my last message, unread count, live score tag | — |
| Search mode | Chats section (name match highlighted) + People section; Cancel/Escape/Back leaves; scrolling hides the keyboard | — |
| Conversation | day separators, "new messages" divider, jump-to-bottom button, skeleton rows while loading, scroll up = `history` | — |
| Message menu | long-press / right-click: message lifts, 5 reactions above, actions below: Reply · Copy · Save (media) · Forward · Report · Mute user (staff) · Delete | — |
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
| 5 | **House rules gate (18+)** | `config.rules`, `hello.rulesAccepted` | `rules` |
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
| Chat theme page | colours / sizes of the OddsClub theme (`src/chat/theme.ts`) | default theme look |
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

### A. Things only a betting-community chat can do (our moat)

1. **Live Activities / ongoing notification for a followed match** [app + server] — score and minute on the iPhone lock
   screen / Dynamic Island and an Android ongoing notification, updated from the `matches` stream; one tap opens the
   match room. Neither WhatsApp nor Telegram has this.
2. **Follow a match** [server] — a bell on a match room: notifications for goals/red cards (`ev` messages already exist)
   and for replies, without the room's chatter. Today match rooms never notify except replies.
3. **Match room "pulse"** [app] — a live bar above the conversation: messages per minute, top reactions, "🔥 the room is
   exploding" after a goal. Make the goal moment feel like a stadium: confetti / haptic burst when an `ev` goal arrives.
4. **Prediction polls per match** [server] — "Who wins?" 1 / X / 2 with live percentages, closes at kick-off, result
   shown at full time, a streak counter on the profile. Fun and sticky, and safer than "tips".
5. **Bet slip card** [server] — share a slip as a rich card (teams, market, odds from the board, partner logo +
   promo code button) instead of a screenshot. Fits the rules: the promo code is the partner's own.
6. **One-tap partner promo card** [app] — the partner's code with copy button and sign-up link pinned in the help chat
   and match rooms (data already in `partners`).
7. **Odds-move alerts in the match room** [server] — "Home odds 2.10 → 1.85" as a system row, like goal events.
8. **Reputation & badges** [server] — badges for accurate predictions, helpful answers, years in the club; shown like
   role badges (`Profile.badge` already exists). Group question badges already work.
9. **Watch-party voice rooms** [server] — audio-only room during a live match (WebRTC / LiveKit), "join the commentary".
10. **Responsible-gambling tools built in** [app + server] — quiet hours, "take a break" that mutes betting-related
    rooms for 24 h / 7 days, helpline in the account screen. Builds trust (and helps with app-store review).

### B. Messaging features people expect (WhatsApp/Telegram parity)

| Feature | Today | Needs |
|---|---|---|
| Edit a sent message (with "edited") | ✗ | [server] `edit` action, `editedAt` field, 15-min window |
| Delete for everyone vs for me | soft delete for everyone only | [app] local "delete for me" |
| Pin messages in a group / help chat | ✗ (only room rules are pinned) | [server] `pinned` on room |
| More reactions (any emoji) | 5 fixed | [server] widen `REACTIONS` set (or allow a curated 20) |
| Sticker messages (send a sticker alone) | stickers only inside the photo editor | [server] `sticker` message kind |
| GIFs | ✗ | [server] proxy a GIF provider (Tenor/GIPHY) |
| Mentions `@name` with notification | ✗ | [server] parse mentions in `send`, notify like a reply |
| Threads / topics in big groups | ✗ | [server] |
| Message search | ✗ (texts are encrypted) | [app] search **downloaded** messages on device; or [server] a separate search index |
| Saved messages / bookmarks | ✗ | [app] local, or [server] |
| Drafts per chat | ✗ | [app] |
| Scheduled messages | ✗ | [server] |
| Mute any chat (not only groups) for 8 h / 1 week / forever | groups only, no duration | [server] extend `push-prefs` |
| Archive / pin chats in the list, chat folders | ✗ | [app] (local) |
| Last-seen privacy, read-receipts off | ✗ | [server] member settings |
| Block from any message / person card | private chats only | [server] global block list |
| Link previews | links are banned for members | — (keep for safety; team links could get previews) |
| Video messages / files | ✗ | [server] new upload kinds |
| Multi-device sessions list | ✗ | [server] |
| Offline send queue | ✗ | [app] queue with `clientId`, retry on reconnect |
| Auto-translate messages | ✗ | [server] translate on demand (we already have many languages) — big win for an international football crowd |

### C. App quality that makes it feel better than the rest

- **Instant start**: cache the last `hello` on disk, draw it immediately, then refresh.
- **Optimistic everything**: messages, reactions, joins appear at once; roll back with a toast on error.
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
- [ ] 18+ and responsible-gambling notices as on the website.
