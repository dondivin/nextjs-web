# TalkBie Chat — mobile app screens

Every screen the mobile chat app needs: its **name**, **what it does**, **who sees it**, **how you get there**, **what is
on it**, **what the user can do** (with the API call behind it) and **its states** (loading, empty, error…).

Companion document: [CHAT-MOBILE-API.md](CHAT-MOBILE-API.md) (every API call, live event, data shape and limit). Section
numbers like "API §8.2" point there. All texts on screen come from the server's translations (`strings`), never
hard-coded. "Web:" names the matching part of the website (`/<lang>/chat`) so you can open it and compare.

**Legend**
- 👤 anyone (also signed out) · 🔒 signed-in member · 🛡 the team (staff) · ⭐ new screen proposed (not on the website yet)
- **Sheet** = slides up from the bottom (on phones) · **Screen** = full page with Back · **Overlay** = on top, dims the rest

---

## Screen list at a glance

| # | Name | Type | Who | What it is for |
|---|---|---|---|---|
| **A** | **Start & account** | | | |
| A1 | Splash / Connecting | Screen | 👤 | Opens the live connection, shows the cached chat |
| A2 | Chat unavailable | Screen | 👤 | The live connection can't be made |
| A3 | Welcome (sign-in prompt) | Sheet | 👤 | Invite to sign in, or continue as a guest |
| A4 | Sign in | Screen | 👤 | Email + password |
| A5 | Create account | Screen | 👤 | Username, email, password, avatar |
| A6 | Forgot password | Screen | 👤 | Ask the team to approve a password reset |
| A7 | Reset status | Screen | 👤 | Waiting / declined / expired |
| A8 | New password | Screen | 👤 | Set a new password after approval |
| A9 | House rules | Sheet | 🔒 | Read and accept the rules before taking part |
| **B** | **Chat list** | | | |
| B1 | Chat list (home) | Screen | 👤 | Every conversation, tabs, unread counts |
| B2 | Search | Screen state | 👤 | Find chats and people |
| B3 | Online now strip | Part of B1 | 👤 | Who is online right now |
| B4 | Chat requests | Part of B1 / Screen | 🔒 | Incoming private-chat requests, and invitations to groups and channels from people I don't chat with |
| B5 | Notifications card | Part of B1 | 🔒 | Offer to turn on notifications |
| **C** | **Conversation** | | | |
| C1 | Conversation | Screen | 👤 | Read and write messages (all kinds of chats); small lines in the middle say who joined, who invited them, who left, a new name… (API §8 `sys`). An invitation to a group or channel is a card: a tap anywhere opens its page, Join is under it. A link being looked up shows over the message box |
| C2 | Message menu | Overlay | 👤 | Reactions + actions on one message |
| C3 | Reply bar | Part of C1 | 🔒 | Shows the message you are replying to |
| C4 | Composer | Part of C1 | 🔒 | Type, attach, record, send |
| C5 | Voice recorder | Part of C1 | 🔒 | Record a voice message |
| C6 | Photo picker & album | Screen | 🔒 | Choose one or several photos |
| C7 | Photo editor | Screen | 🔒 | Crop, rotate, draw, stickers, caption |
| C8 | Sticker tray | Sheet | 🔒 | Team + personal stickers for the photo editor |
| C9 | Picture viewer | Overlay | 👤 | A picture full screen, save it |
| C10 | Forward to… | Sheet | 🔒 | Send a copy to up to 5 chats |
| C11 | Match header & events | Part of C1 | 👤 | Score, minute, goals and cards in a match room |
| C12 | Match stats | Screen | 👤 | Statistics, line-ups, timeline (no odds in the app) |
| C13 | Locked / join gate | Part of C1 | 👤 | Why you can't read or write here |
| C14 | Message info ⭐ | Screen | 🔒 | Who received / read my message |
| **D** | **People & private chats** | | | |
| D1 | Person card | Sheet | 👤 | Someone's profile + request / open / block |
| D2 | Send chat request | Part of D1 | 🔒 | Request with a short note |
| D3 | Requests & blocked ⭐ | Screen | 🔒 | All requests (in / out) and blocked people |
| **E** | **Groups & channels** | | | |
| E1 | Group info | Screen | 👤 | About, rules, members, mute, leave |
| E2 | Join group (questions) | Sheet | 🔒 | Rules + questions to join |
| E3 | Create group / channel | Screen | 🔒 | New room |
| E4 | Room settings | Screen (tab) | 🔒 admin | Edit everything about the room |
| E5 | Members & requests | Screen (tab) | 🔒 admin | Accept, remove, make admin, invite |
| E6 | Invite people | Sheet | 🔒 admin | Search members to invite |
| E7 | Invite link | Part of E5 | 🔒 admin | Copy / share / reset / turn off the link |
| E8 | Join by link | Screen | 👤 | Landing from an invite link |
| E9 | Archive / delete room | Dialog | 🔒 owner | Remove a room |
| **F** | **Me & settings** | | | |
| F1 | Account | Screen | 🔒 | My profile and all my settings |
| F2 | Edit profile | Screen | 🔒 | Name, photo, colours |
| F3 | Who can message me | Part of F1 | 🔒 | Private-chat privacy |
| F4 | Notifications | Part of F1 | 🔒 | On/off, show message text |
| F5 | Appearance: Theme | Screen | 👤 | 8 chat looks |
| F6 | Appearance: Bubbles | Screen | 👤 | Bubble shapes |
| F7 | Appearance: Wallpaper | Screen | 👤 | Wallpapers + darkness |
| F8 | Appearance: Font | Screen | 👤 | Chat text font |
| F9 | Language | Screen | 👤 | App language |
| **G** | **Shared pieces** | | | |
| G1 | Confirm dialog | Dialog | 👤 | "Are you sure?" |
| G2 | Line of the page (no toasts) | In the page | 👤 | What went wrong or has to be known |
| G3 | Avatar | Component | 👤 | Photo, or colour gradient with initials, online dot |
| G4 | Skeletons & empty states | Component | 👤 | Loading placeholders, "nothing here" |
| **H** | **Team (staff)** | | | |
| H1 | Team inbox | Screen | 🛡 | Every member's help chat |
| H2 | Moderation in a chat | Part of C1/C2 | 🛡 | Delete, mute, report counts |
| **I** | **Proposed new screens ⭐** | | | |
| I1–I8 | Follow a match, Prediction poll, Bet slip card, Live score on lock screen, Saved messages, Chat folders, Take a break, Mentions | | | Ideas from API §15 |

---

## Navigation map

```
A1 Splash ──► (signed out) A3 Welcome ──► A4 Sign in ◄──► A5 Create account
     │                         │                │
     │                         │                └──► A6 Forgot ──► A7 Status ──► A8 New password
     │                         └── Continue as guest
     ▼
B1 Chat list ──┬── tap a row ──────────► C1 Conversation ──┬── long-press ─► C2 Message menu ─► C10 Forward
   (tabs)      │                                           ├── 📎 ─► C6 Picker ─► C7 Editor ─► C8 Stickers
               ├── search ─► B2 Search ─► D1 Person card   ├── 🎤 ─► C5 Recorder
               ├── online strip / request ─► D1             ├── tap photo ─► C9 Viewer
               ├── + New ─► E3 Create room                  ├── tap header (group) ─► E1 Group info ─► E4/E5
               └── account ─► F1 Account ─► F2…F9           ├── tap header (person) ─► D1 Person card
                                                            └── match: "Match stats" ─► C12
Deep links: /<lang>/chat/<room> ─► C1 · /<lang>/chat/join-<token> ─► E8 · notification tap ─► C1
```

---

## A. Start & account

### A1 · Splash / Connecting
- **What it does:** starts the app, opens the live connection (`GET /chat-api/stream`) and loads the configuration
  (`GET /chat-api/config`, API §3.1). If a copy of the last chat list is saved on the phone, show it at once and
  refresh it when `hello` arrives.
- **Who:** everyone. **Comes from:** app launch, notification tap, deep link.
- **On screen:** logo, a thin progress indicator (no blocking spinner if a cached list exists).
- **Goes to:** B1 Chat list (or the room from the deep link / notification). Signed out → A3 offered over B1.
- **States:** no `hello` after 12 s → A2.

### A2 · Chat unavailable
- **What it does:** explains that the chat can't connect right now and keeps retrying in the background.
- **On screen:** icon, title, short text, **Try again** (primary). Web: the "not available" gate.
- **Notes:** also shown when the stream sends `error`. Offline (no network) → say so plainly.

### A3 · Welcome (sign-in prompt)
- **What it does:** shown once each time the chat opens while signed out: "Sign in to chat with the community".
- **On screen:** title + intro (`auth.guestIntro`), **Sign in** (primary), **Create account** (secondary),
  **Continue as guest** (text button).
- **Guest can:** read the lounge, match rooms and public groups; everything else asks to sign in.
- Web: `#authSheet` in guest mode.

### A4 · Sign in
- **What it does:** signs in with email + password → `login` (API §8.1).
- **On screen:** email, password (show/hide eye), **Sign in** (primary), "Forgot password?" (text), "Create account" (text).
- **Errors:** wrong email/password (`auth.err.invalid`), locked 10 min after 8 tries (`auth.err.locked`).
- **After:** save the token and `exp` securely (Keychain / Keystore; sign in with header `x-oc-client: app`), reconnect
  the stream, register for notifications.
- **Special:** if a password reset is waiting on this phone (A6 was used), show its status (A7) instead.

### A5 · Create account
- **What it does:** creates a member → `signup`, then optional photo → `avatar`.
- **On screen:** avatar preview with a **colour gradient picker** (shuffle button = random gradient) and "Add photo";
  username (2–24 characters, help text); email; password (≥ 8, hint); **Create account** (primary); "I have an account".
- **Errors under the field:** name taken / not allowed, email used / invalid, password too short.
- **After:** goes to A9 House rules the first time the user wants to post.

### A6 · Forgot password
- **What it does:** there is no email service; the request goes to the team, who approve it in the back office → `forgot`.
- **On screen:** email, optional note to the team ("I changed phone…"), **Send request**, "Back to sign in".
- **After:** stores `{id, token, email}` on the phone (only this phone can finish) → A7.
- **Limit:** 3 requests per email per day.

### A7 · Reset status
- **What it does:** shows how the request is going → `reset-status` (checked on open and every 20 s while visible).
- **States (one layout, text changes):**
  - **Waiting** — "The team will look at your request" · **Cancel request** / **OK**
  - **Approved** → goes straight to A8
  - **Declined** — **Ask again** / **OK**
  - **Expired** (7 days waiting, or 48 h after approval) — **Ask again** / **OK**
- Web: `#authSheet` notice mode.

### A8 · New password
- **What it does:** after approval, choose a new password → `reset`; the user is signed in.
- **On screen:** "New password for <email>", password + hint, **Save and sign in**.

### A9 · House rules
- **What it does:** the team's house rules (Chat settings → rules: icon, title, text in the user's language). Accepting
  is required before posting, reacting, sending requests, joining groups → `rules`.
- **Who:** signed-in members who haven't accepted (`hello.rulesAccepted = false`). Guests see it read-only from the pinned bar.
- **On screen:** list of rules with their icons (age, heart, no links, shield, tag, clock, ball), **I'm 18+ and I accept** (primary), **Not now**.
- **Opens:** automatically on the first post / reaction attempt, or from the pinned bar "House rules" in C1.
- Web: `#rulesSheet`.

---

## B. Chat list

### B1 · Chat list (home)
- **What it does:** the app's home: every conversation the user can see, newest activity first, with unread counts.
- **Who:** everyone (guests see the lounge, matches and public groups).
- **Top bar:** title (lounge "chat title" from settings), **search** field, **+ New** (only if the role can create
  groups/channels), **account** button (avatar) → F1, **appearance** (palette) → F5.
- **Tabs:** **All** · **Matches** (badge = unread in match rooms) · **Live** · **Upcoming**. All = everything except
  match rooms; the other three = match rooms only.
- **Order:** 1. help chat with the team (members) 2. Community lounge 3. (in Matches: live first) 4. the rest by last
  activity. Rows that move glide to their new place.
- **Each row:** avatar (G3) with online dot for people; title; tags (**Partner** on the help chat, **Channel**,
  **LIVE** + score on live matches); preview line; time; unread bubble; my tick (✓ / ✓✓ / ✓✓ blue) when the last
  message is mine.
- **Preview line shows (first match wins):** "Ana is typing…" / "3 people are typing" · latest reaction ("Ana reacted
  ⚽ to "Great goal"") · group not readable: its description / "Invited" / "Request sent" · private chat waiting:
  "Waiting for an answer" · match event: "⚽ 23' Saka" · "You: …" / "Ana: …" / 📷 Photo / 🎤 Voice message · hints
  when empty.
- **Also on this screen:** B3 Online now, B4 Requests, B5 Notifications card.
- **Data:** `hello`, then live `msg`, `peersDelta`, `pm`, `groups`, `matches`, `receipt` (API §7).
- **Actions:** tap → C1. Long-press (app) → mute group / mark read ⭐ / leave.
- **States:** loading skeleton rows · tab empty ("No matches right now", `chat.filter.none`) · offline banner.
- Web: `#messenger .m-side`, `#rooms`, `#seg`.

### B2 · Search
- **What it does:** like WhatsApp/Telegram search. Tapping the search box hides the tabs, cards and header.
- **Sections:** **Chats** (rooms whose name matches, letters highlighted) → **People** (`people`, needs ≥ 2 letters;
  people already in a private chat show under Chats; a role without private chats searches rooms only).
- **Each person:** avatar, name (highlighted), status tag (Request sent / Wants to chat / Blocked), online dot → tap = D1.
- **States:** hint before typing (guest hint differs) · skeleton while searching people · "No results for "x"".
- **Leave:** Cancel, ✕ clears, Back. Scrolling hides the keyboard.
- Web: search mode (`#roomSearch`, `#srchChats`, `#pplSearch`).

### B3 · Online now strip
- **What it does:** horizontal row of avatars of people online right now (team first, then A→Z), "+ N guests", count.
- **Tap:** D1 Person card. Hidden while searching. Data: `peers`. Web: `#pplOnline`.

### B4 · Chat requests (on the list)
- **What it does:** incoming private-chat requests at the top of the list, with count.
- **Each card:** avatar, name, their note in quotes (or "wants to chat"), **Accept** (primary), **Decline**, **Block** (text, with G1 confirm) → `chat-respond`.
- New request while the app is open → the requests card on the chat list (no toast). Web: `#pplReq`.

### B5 · Notifications card
- **What it does:** offers notifications once to signed-in users: "Get notified of new messages".
- **On screen:** bell icon, title, text, **Not now** (hides for 14 days), **Turn on** (asks the phone's permission,
  then registers the device → `push-subscribe { native }`, API §8.7).
- Hidden when already on, refused, or not set up on the server. Web: `#pushCard`.

---

## C. Conversation

### C1 · Conversation
- **What it does:** one chat: read, write, react, reply. **One screen for every kind of chat**, with small differences:

| Kind | Header title / subtitle | Who can write | Specials |
|---|---|---|---|
| Community lounge | Lounge name / "Ana, Ben and 3 others here" or subtitle | members (or team only if set) | pinned house rules |
| Match room | "Home vs Away" / league | members | C11 score + events, "Match stats" → C12 |
| Group | name / "Group · 24 members" | members (after answering required questions) | tap header → E1; ⚙ Manage (admins); Leave |
| Channel | name / "Channel · 1.2k members" | owner, admins, team | members read & react |
| Private chat | person / online · last seen · typing… | the two members | tap header → D1; Block; "Waiting for an answer" until accepted |
| Help chat (member) | team member's name + **Partner** tag / last seen | member + team | photos and voice always allowed |
| Help thread (team) | member's name | team + member | see H1 |

- **Header:** Back, avatar, title, subtitle (typing / online / last seen / members / who's here), extra buttons:
  **Manage** (group admins), **Leave** (group members), **Block** (private chat), score pill (match).
- **Pinned bar:** house rules (opens A9) — in a group, its own rules instead.
- **Message list:** day separators (Today / Yesterday / date), "New messages" divider, my bubbles right / others
  left, sender name + colour + role/question badges + team badge in shared rooms, avatars, time, ticks on mine
  (✓ sent · ✓✓ delivered · ✓✓ blue read · 🕒 sending · ⚠ failed with Retry), reactions under the bubble with counts,
  "Forwarded" label, quoted message (tap → jump to it), pictures (blurred thumbnail → download with size → full),
  voice (play, waveform, time, size; next voice plays after), "Photo expired", locked media card, match events.
- **Bottom:** C3 reply bar, C4 composer — or a gate instead (C13).
- **Actions:** long-press / ⋯ → C2 · swipe right → reply (C3) · scroll up → older messages (`history`, 40 per page,
  "Beginning of the conversation" at the end) · jump-to-bottom button with new count · typing → `presence {typing}`.
- **While open:** `presence {room}` (so no notification is sent for it), `receipt read` for one-to-one chats and groups
  I'm in, unread cleared.
- **States:** skeleton rows · empty: "Say hello 👋" (`chat.noMessages`) / agent hint in the help chat / lounge hint.
- Web: `#messenger .convo`, `#wall`, `.c-head`.

### C2 · Message menu
- **What it does:** long-press (or ⋯): the message **lifts** over a blurred background, 8 reactions and a **+** above, actions below
  (iOS context-menu style).
- **Reactions:** ❤️ 👍 😂 😮 😢 🙏 🔥 👏, and + for any emoji (sheet with search) — one per person, tapping mine again removes it → `react`.
- **Actions (only those allowed show):** Reply · Copy (text) · Save (picture/voice, unless no-save) · Forward (→ C10) ·
  Report / Reported (others' messages) · Mute <name> / Unmute (🛡) · Delete (mine, or any for 🛡, after G1) ·
  Info ⭐ (→ C14, my messages in groups).
- Closes on outside tap, Back, or after any action. Web: `#ctx`.

### C3 · Reply bar
- **What it does:** above the composer while replying: "Replying to Ana", the quoted text, or a photo thumbnail /
  "🎤 Voice message · 0:12", ✕ to cancel. Sent as `reply: {id}` with the message. Web: `#replyWrap`.

### C4 · Composer
- **What it does:** write and send → `send` (text) with an optimistic bubble (`clientId`).
- **Parts:** emoji button (keyboard), text box (grows, max length from settings, counter near the limit),
  **📎 attach** (only where pictures are allowed — API §5.1), **🎤 mic** when the box is empty (where voice is
  allowed), **Send** when there is text.
- **Slow mode:** after sending in a shared room, Send shows a countdown ring (e.g. 5 s).
- **Pre-check before sending:** the message rules (API §10) — show the reason in a line over the message box (never a toast over a chat) and keep the text.
- **States:** disabled with a reason when muted, banned, not a member, channel (C13).
- Web: `#composer`, `#msgInput`, `#attachBtn`, `#micBtn`, `#sendBtn`.

### C5 · Voice recorder
- **What it does:** tap the mic → records (short start sound), live waveform and timer, max length from settings.
  **Send** (stop sound) or **Delete** (soft sound). Then `voice` upload with a progress ring and ✕ to cancel.
- **Notes:** asks for microphone permission once; iOS records AAC (`.m4a`). Web: `REC` in engine.

### C6 · Photo picker & album
- **What it does:** choose one or several photos (up to 10 in one album) from the gallery or the camera → opens C7.
- **Notes:** photos sent together share a `batch` id so slow mode counts them as one post. Shown in the chat as they upload, each with a progress ring and its place ("2 of 4").

### C7 · Photo editor
- **What it does:** edit before sending (WhatsApp/Telegram style).
- **Tools:** crop (free · square · 4:3 · 16:9, drag handles) · rotate · flip · draw (6 colours, 2 sizes) · stickers
  (C8; move, resize, delete) · zoom · undo · reset · remove this photo (album) · strip of the album's photos.
- **Bottom:** caption field + **Send** → `image` for each photo (caption on the first / each).
- Web: the `.pe` editor in engine.ts.

### C8 · Sticker tray
- **What it does:** stickers to put on a photo in the editor: **team stickers** (config) and **my stickers**
  (`stickers`); **+** turns any picture into a personal sticker (`sticker`, max 60); long-press mine → remove
  (`sticker-remove`). The first tile puts any **emoji** on the photo.

### C9 · Picture viewer
- **What it does:** the photos and videos of the chat, full screen. The one tapped grows out of its bubble; sliding goes
  through all the others (older ones are loaded on the way); ✕, Back or a drag up or down closes.
- **Closing goes to the one on screen, not to the first one:** the chat follows behind (`ConversationGallery.show`), and the
  picture flies back into its own bubble (`OcMediaSpots`).
- **On screen:** pinch or double tap to zoom, **Save** (hidden when the room disallows saving), sender + time, caption, and a
  video's bar. A tap hides the bars. The video tapped plays at once; one slid to waits for a tap.
- Left out: view-once photos, locked or expired ones, GIFs.
- Also used for profile photos and group photos (tap the big avatar in D1 / E1).

### C10 · Forward to…
- **What it does:** send a copy of a message to up to **5** of my chats → `forward`.
- **On screen:** preview of what is forwarded, search box, list of chats I can post in (checkboxes, avatars), counter
  "2 / 5", **Send**.
- **After:** nothing is said when it went (the chats show it); what was refused is a line of the page.
- Hidden for messages that can't be forwarded (room setting, no-save media, locked). Web: `#fwdSheet`.

### C11 · Match header & events (match rooms)
- **Score pill:** live dot + "2 – 1" + minute · "FT" · or "Starts 20:45". Updated by `matches`.
- **Event rows:** ⚽ goal / own goal / penalty, 🟨 yellow, 🟥 red / second yellow, minute (+ added), scorer, assist,
  score after the goal, "Goal cancelled (VAR)". Not counted as unread. Make goals feel big (haptic, animation).

### C12 · Match stats
- **What it does:** details of a match → `GET /match-api/detail?id=` (API-Football matches only).
- **Tabs:** statistics (possession, shots…), line-ups, timeline, no odds (the app is for everyone; the website has them),
  round / venue / referee. Web: the match details sheet (`md*` in engine.ts).

### C13 · Locked / join gate (bottom of C1)
- **What it does:** replaces the composer and explains what is needed:

| Situation | Text | Button |
|---|---|---|
| Signed out | Sign in to join the conversation | Sign in → A4 |
| Rules not accepted | Accept the house rules | Read rules → A9 |
| Muted | You are muted | — |
| Banned | Read-only | — |
| Group, not a member (open) | Join to write | **Join** → `group-join` / E2 |
| Group, ask to join | Request to join | **Ask to join** / "Request sent" |
| Invited | You're invited | **Accept** / **Decline** |
| Required questions not answered | Answer the questions to write | **Answer** → E2 |
| Channel (member) | Only admins post here | — |
| Lounge team-only | Only the team posts here | — |
| Private chat waiting | Waiting for <name> to accept | **Cancel request** |
| Group not readable | "Members only" card instead of messages | Join / Ask |

- Locked media inside messages: padlock card "Sign in to see" / "Join the group to see" / "Only the team can see".

### C14 · Message info ⭐
- **What it does:** for my message in a group: who received it and who read it (from group receipts, API §8.3); in
  one-to-one chats: delivered / read times. Data already exists; screen is new.

---

## D. People & private chats

### D1 · Person card
- **What it does:** someone's profile and what I can do with them.
- **On screen:** big avatar (tap → C9), name, role badge, "Team" tag, online now / offline, and one message +
  buttons depending on the relation:

| Relation | Message | Buttons |
|---|---|---|
| It's me | "This is you" | Done |
| I'm signed out | "Sign in to chat with Ana" | Not now · **Sign in** |
| They are the team | — | Not now · **Message the team** |
| None, my role can't do private chats | "Your role can't start private chats" | **Done** |
| None, they accept nobody | "Ana doesn't take new private chats" | **Done** |
| None, they accept everyone | "Ana accepts messages from anyone" | Not now · **Message** |
| None (ask first) | "Ana must accept first" + note field (D2) | Not now · **Send request** |
| Request sent | "Request sent to Ana" | Cancel request · **Done** |
| They asked me | their note | Block · Decline · **Accept** |
| Chatting | — | Block · Not now · **Open chat** |
| I blocked them | "You blocked Ana" | Unblock · **Done** |

- **Calls:** `chat-request`, `chat-respond`. Web: `#personSheet`.

### D2 · Send chat request
- Part of D1: optional note (≤ 140 characters, rules apply) sent with the request. After sending: "Request sent" on the page + the chat
  appears in the list as "Waiting for an answer". Limits: 10 pending, 20 a day, 7 days before asking again after a decline.

### D3 · Requests & blocked ⭐
- **What it does:** one place for **Received** (accept / decline / block), **Sent** (cancel) and **Blocked** (unblock).
  On the website these are spread over the list and the person card; a native app benefits from a dedicated screen
  (entry: F1 Account and the B4 header). Data: `pms` (API §6 `PmRel`).

---

## E. Groups & channels

### E1 · Group info
- **What it does:** everything about a group or channel, for anyone who can see it → `room-info`.
- **On screen:** photo or colours (tap → C9), name, "Group · 24 members", how people join (open / ask / invite),
  description, rules, members list with **Owner / Admin / Team** labels and badges, member count.
- **Buttons (as allowed):** **Join** / **Ask to join** / **Accept invite** · **Mute notifications** switch
  (`push-prefs mute`) · **My answers** (edit → E2) · **Share invite link** (admins) · **Manage** (admins → E4) ·
  **Leave group** (members, not the owner; G1 confirm) → `group-leave`.
- Web: `#groupSheet`.

### E2 · Join group (rules + questions)
- **What it does:** before joining (or later to change answers): the group's rules and its questions (choices or
  short text; required ones marked) → `group-join {answers}` / `group-answers`.
- **Notes:** some answers become **badges** next to the member's name (for everyone or for admins only) — say so under
  the question. Web: `#answerSheet`.

### E3 · New group, and New channel: two things, two paths
A group has **members** who join; a channel has **followers**. They start in different places, have their own page and words, and one
never becomes the other (the server refuses: `rooms.err.kindFixed`).

| | New group | New channel |
|---|---|---|
| Starts from | Groups tab, New chat, Find groups | Updates tab under Channels, Find channels |
| Step 1 | `NewGroupView`: who is in it, from my contacts (can be skipped) | `ChannelFormView`: picture, name, description |
| Step 2 | `GroupFormView`: picture and name | – |
| After Create | `room-create`, `room-photo`, `room-member {invite}` for each chosen person; its chat opens | `room-create`, `room-photo`, `room-invite {get}`; the channel opens with E7 (its link) on top |
| Ready settings (`ocReadyRooms`) | private: only its members see it, by invitation or link, no reading before joining; everyone writes, members see and can message each other, only admins send links | everyone finds it, follows directly, reads before following |
| Only there | encryption (can't be undone), who writes, who sends links, members seeing and messaging each other, join questions, rules, blocked words | – (a channel that has rules, questions or blocked words from before keeps them and can change them) |

- **An announcement group:** "Members can send messages" off. The others read, react, vote and are in its calls (an admin starts them); a line in place
  of the message box says only the admins write (`OcGate.adminsOnly`).
- **Turning "see and message each other" on in a group from before** says that people who joined while it was off will be seen.
- Each needs its own right (`perms.createGroups`, `perms.createChannels`; the team: both). Without it the button isn't there.
- **Ready as it is:** a name is enough. One card **Settings** says what it will be; a tap opens everything of E4.
- It is made once: a picture or an invitation that fails makes no second one. Its chat opens and says what is missing (who could not be invited, by name).
- **Something missing:** the page glides to the first wrong field (opening Settings when it is in there) and the keyboard is ready.

### E4 · Group settings, Channel settings (tab "Settings"; `GroupFormView`, `ChannelFormView` with a `groupId`)
- **What it does:** owner / admins / team edit the room → `room-update` (send **all** fields), `room-photo`, `room-color`.
- **Sections:**
  - Picture: photo (upload / remove) or one of 10 colour gradients
  - Name, description, rules
  - How to join: open · ask to join · invite only
  - Who sees it: everyone · signed-in members · hidden
  - Read before joining (on/off)
  - Forwarding allowed (on/off)
  - Join questions editor: up to 8 questions, choice/text, options, required, badge (none / admins / everyone)
  - Blocked words (one per line, up to 100)
  - Danger zone: Archive / Delete (owner → E9)
- Web: `#roomSheet` Settings tab.

### E5 · Members & requests (tab "Members")
- **What it does:** manage people → `room-members`, `room-member`.
- **Sections:** **Requests** (accept / decline, with their answers) · **Invited** (cancel) · **Members** (owner first,
  admins, then members; answers visible to admins; actions: make admin / remove admin (owner/team), remove).
- **Top:** **Invite people** (→ E6), **Invite link** (E7). Badge on the tab = waiting requests.

### E6 · Invite people
- **What it does:** search members by username (`people {q, room}`) and invite (`room-member invite`). Someone who
  had asked to join is accepted instead.

### E7 · Invite link
- **What it does:** `https://<site>/<lang>/chat/join-<token>` → `room-invite`.
- **Buttons:** Copy · Share (system share sheet) · **Reset link** (old one stops) · **Turn off**. Works even for
  invite-only rooms. Shared links show the group's name and photo in WhatsApp & co. (public rooms).

### E8 · Join by link
- **What it shows:** the group's picture, name, size, description, rules, and what Join does (`join-look`); already in it → Open chat.
- **What it does:** landing when opening an invite link → `join-link`. Signed out → sign in first (keep the token),
  then join automatically and open the room. Bad / reset link → "This invite link doesn't work any more".

### E9 · Archive / delete room
- **What it does:** owner (or team) → `room-remove`. **Archive** = hidden, history kept. **Delete** = room, members and
  all messages erased for good (G1 confirm with the room name, red button).

---

## F. Me & settings

### F1 · Account
- **What it does:** the signed-in user's hub. Web: `#authSheet` account mode.
- **On screen:** avatar, "Signed in as Ana", email (team: "Edit in the back office"), **Edit profile** (→ F2),
  **Who can message me** (F3), **Notifications** (F4), **Appearance** (→ F5), **Language** (→ F9),
  **Requests & blocked** (→ D3 ⭐), **House rules** (A9), **Sign out** (`logout` + stop notifications on this phone),
  **Privacy policy** (the website's page, inside the app; also linked beside the terms at sign-up).

### F2 · Edit profile
- **What it does:** change name (`profile {name}`), photo (`avatar`, or remove), colours (`profile {gradient}`).
- Same avatar picker as A5. Changes reach everyone live (`profiles` event).

### F3 · Who can message me
- **Choices (radio):** **Ask first** (requests, default) · **Anyone** (chat opens at once) · **Nobody** (no new private
  chats; current ones stay) → `pm-policy`.

### F4 · Notifications
- **Switch** on/off for this phone (asks permission; if refused, explains how to allow it in the phone's settings) ·
  **Show message text** on the lock screen (`push-prefs {preview}`) · list of **muted groups** (unmute) ⭐.

### F5 · Appearance — 1. Theme
- **App:** step 1 is the theme of the whole app (MOBILE-APP-DESIGN §4.2). The website's 8 chat themes are step 2, with the wallpaper (F7). Order: theme → chat theme and
  wallpaper → bubbles → font.
- **What it does:** the look of the chat, saved on the phone. **8 themes:** TalkBie (the team can edit its colours),
  WhatsApp, WhatsApp Dark, Telegram, iMessage, Messenger, Discord, Signal. Each card = a small live preview + name +
  description. Picking one goes to step 2 (Discord skips to step 3: no bubbles).

### F6 · Appearance — 2. Bubbles
- **App:** Rounded (ours, the default), Classic, Curl, Pill, Card, Outline, Comic, Leaf, Soft, Square, Lines (`oc_bubble_style.dart`). First comes
  "The theme's own". Lines = no bubbles: everybody on the left with a picture and a name, me too.
- **Shapes:** theme default, classic, curl, pill, card, outline, comic, leaf — previewed in the chosen theme's colours.

### F7 · Appearance — 2. Chat theme and wallpaper
- **Chat themes (app):** Like the app (default), Navy, Mint, Forest, Garden, Ocean, Sunset, Lines, Azure = the website's TalkBie, WhatsApp, WhatsApp Dark, Telegram, iMessage,
  Messenger, Discord, Signal, under names of our own (other companies' trademarks don't belong in a store app). For all chats or for one. Only the chat changes: its header, messages,
  message box and menus, the phone's clock on top. A theme brings its bubbles and wallpaper; what the member picked (bubbles, wallpaper, font) stays. Colours were darkened where the
  website's could not be read (4.5 to 1, checked by `chat_theme_test.dart`). They don't change with Night: Forest, Navy and Lines are the dark ones.
- **App:** its own page (`WallpaperView`) from Account, from a person's or a group's page and from the chat list's long-press menu (the lounge and the
  help chat have no page of their own); the same picker is step 2 of Appearance. For all chats, or for one ("Same as my other chats" undoes it). My photo, the
  team's, patterns, colours; "Darken" 0–80 % for a picture. Applies at once. What is written outside a bubble gets a small card (`OcOnWall.plate`).
  Signing out deletes my photos.
- **Choices:** theme's own, plain colour, and the team's wallpapers (photos or patterns). Darkness slider 0–80 % for
  the chosen wallpaper.

### F8 · Appearance — 4. Font
- **App:** 13: Club (ours), Rounded (Nunito), System, Readable (Atkinson Hyperlegible), then the website's nine others by name. For the words of messages and the message box. All files are in
  the app (nothing is downloaded); each is scaled to look as big as ours (`OcChatFont.scale`).
- **Choices:** theme font, phone font, Inter, Poppins, Fredoka, Oswald, Exo 2, Merriweather, Playfair Display,
  Space Mono, Patrick Hand, Atkinson Hyperlegible — each card written in its own font.

### F9 · Language
- **What it does:** the app's language (any language enabled in the back office, right-to-left supported). Changes the
  texts, the error messages (`x-oc-locale`) and the notifications' language (re-register the device).

---

## G. Shared pieces

### G1 · Confirm dialog
- "Are you sure?" in the chat's theme: title (the question), explanation, **Cancel**, action button (red when it
  destroys something). Used for: leave group, block, delete message, archive / delete room, remove member.

### G2 · Line of the page (there are no toasts, owner's rule of 30 December 2026; see `MOBILE-APP-DESIGN.md` §7)
- Every server error (already translated) and what has to be known, as a line that is part of the page. What worked is not said: the
  screen shows it, or the button says it for a moment ("Link copied").

### G3 · Avatar
- Photo, or the person's colour gradient with initials; groups: photo or room colours; matches: team logos; the team:
  its chat photo. Green dot when online. Sizes 32 / 40 / 46 / 72.

### G4 · Skeletons & empty states
- Skeleton rows for the list, messages and search; friendly empty states with an icon and one sentence (no tables of
  nothing).

---

## H. Team (staff)

### H1 · Team inbox
- **What it does:** for team accounts: every member's help chat, newest first (`threads`, live `thread` events). Tap →
  C1 in help-thread mode (`thread` loads it, send with `dmTo`).
- **Row:** member avatar + name, last message (📷 / 🎤), time, unread, member's last seen.
- Most moderation (reports queue, bans, roles, settings) stays in the web back office `/admin`.

### H2 · Moderation in a chat
- In C1/C2 for the team: delete any message, mute / unmute a member, number of open reports on a message (red badge),
  team badge on own messages, no slow mode, links and codes allowed.

---

## I. Proposed new screens ⭐ (to beat WhatsApp / Telegram — see API §15)

| # | Screen | What it does | Needs |
|---|---|---|---|
| I1 | **Follow a match** | Bell in a match room: notifications for goals, red cards and replies only | server |
| I2 | **Prediction poll** | 1 / X / 2 vote per match, live percentages, closes at kick-off, result + streak on profile | server |
| I3 | **Bet slip card** | Share a slip as a rich card with the partner's code button | server |
| I4 | **Live score on lock screen** | iOS Live Activity / Android ongoing notification for a followed match | app + server |
| I5 | **Saved messages** | Bookmark messages, find them later | app (local) |
| I6 | **Chat folders & pinned chats** | Organise the chat list | app (local) |
| I7 | **Take a break** | Mute betting rooms for 24 h / 7 days, quiet hours, helpline | app + server |
| I8 | **Mentions** | "@Ana" with a notification and a list of mentions | server |

---

## Build order (suggested)

1. A1, A2, A4, A5, A9, B1, C1, C2, C3, C4, G1–G4 — a working chat.
2. C6, C7, C9, C5, C11, C13, B2, B3, D1, D2, B4, F1, F2, F3 — media, people, profile.
3. E1, E2, E8, F4, B5, C10, F5–F8 — groups, notifications, forwarding, appearance.
4. E3–E7, E9, A6–A8, C8, C12, F9, H1, H2 — admins, recovery, team.
5. C14, D3 and section I.

The server side for phones is ready (API §2): token sign-in (`x-oc-client: app`, `refresh`), `GET /chat-api/config`, and
native notifications (Expo / FCM / APNs, once their keys are set on the server).
