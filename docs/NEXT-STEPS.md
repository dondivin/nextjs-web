# OddsClub — what is left, and how to continue (handoff)

Last updated: 2026-12-15. Branch `split-api`. **Nothing since commit `cb07564` is committed**; the owner commits.

This is the task list for any agent (or developer) picking up the work. Read §1–§3 before touching code: they say
where we are going, what must not change, and how this project is built. Then take tasks from §5 **in order**.
When a task is done, tick it here, write a session entry in `docs/PROGRESS.md`, and update the doc it touches.

---

**Store release (2026-12-30):** the texts and the answers to the stores' forms are in `docs/STORE-FORMS.md`. Reviewers sign in with a
fixed code set in the server's `.env` (`REVIEW_EMAILS`, `REVIEW_CODE`; §2 there). **The app is for everyone, like WhatsApp: no odds, bookmakers, promo codes or 18+ in it; those stay on the website.**

## 1. The goal

OddsClub is a sports-betting community: a website (`apps/web`, Next.js), an API with a back office (`apps/api`,
Payload 3 + Next.js on MongoDB) and a **Flutter mobile app** (`apps/mobile`, Stacked MVVM). The current work is
the **chat rebuild** (`docs/chat-rebuilding.md`, order in §31.12): a WhatsApp/Telegram-grade chat on the phone that is
**local-first** (works offline, syncs), **one main phone and up to two linked devices**, signs in **by email code**, and protects private
chats with **end-to-end encryption**. Then stories, 1-to-1 calls, encrypted backup.

Where we are in §31.12:

| Step | What | Server | Phone |
|---|---|---|---|
| 1 | Android build, no guests in the app | ✅ | ✅ |
| 2 | sync, change log, opIds | ✅ | ✅ |
| 3 | local database, send queue, sync engine | — | ✅ |
| 4 | push as sync signal | ✅ | ⛔ waiting for the owner's Firebase / APNs keys |
| 5 | code sign-in, main phone and linked devices, two-step password, Security screen | ✅ | ✅ |
| 7 | **E2EE: private chats + encrypted private groups** | ✅ | 🟡 **in progress (§5.A)** |
| 6 | stories | ✅ | ❌ |
| 8 | calls (1-to-1 voice / video) | ✅ | ❌ (needs TURN) |
| 9 | encrypted backup | ✅ | ✅ |

Server side of everything is built (docs/CHAT-MOBILE-API.md §8.10–8.17) but **not deployed**.

## 2. Rules you must follow (owner's decisions — do not change without asking)

Read `CLAUDE.md`, `docs/HANDOFF.md` §2, and the memory notes the owner keeps. In short:

- **Mobile = Flutter + Stacked (MVVM)**, never Expo / React Native.
- **Foundations first** (skill `foundations-first-architecture`, `docs/MOBILE-APP-DESIGN.md` §7): shared theme,
  widgets, helpers, services, models, API client first; screens only import them; **nothing built twice**. Same for
  new server modules.
- **Screens never call the API or the database.** Services do. Screens read chat data **only through
  `ChatService`** — the single source of chat state, filled from the phone's database *and* the live stream.
- **Reconcile by stable ids**: every copy of a message is matched by its `id` (by `clientId` for mine still on its
  way); an older copy never replaces a newer one (`up`, the server's change stamp). No duplicate state anywhere.
- **Every change goes through the send queue with an `opId`** (messages, reactions, edits, settings) — except
  **delete for everyone**, which waits for the server's answer. **Delete for me** is on the phone only, at once.
- **Designs**: V2 (`design/mobile/screens/8-v2-single-screens/`). A screen without a design is built in the V2 look
  from the shared widgets — no new style.
- **No bottom sheets** in the app: pop-up menu, centered dialog or a full page.
- **No guest mode** in the app (the website keeps guests).
- **Sign-in**: members sign in only **by email code** (code on the account's other device, or by email; optional
  two-step password; sign-in link in the email). Back-office accounts keep a small **"Team sign-in"** (email +
  password). **One main phone and up to two linked devices** (owner, 2026-12-29; before: one device): the main phone
  approves each by comparing a code; signing in elsewhere without linking signs all of them out.
- **E2EE**: private chats and **private** encrypted groups (join by request / invite, not public, ≤ 200 members).
  The phone's chat database **must be encrypted at rest** (SQLCipher, key in the keychain). Build E2EE **all at
  once** (text, attachments, groups) — don't ship part of it.
- **Every text comes from the server** (`apps/api/src/i18n/strings.ts`, en + fr). Add new keys in both languages
  and in `apps/mobile/test/fixtures/config_en.json`.

## 3. How things are built (read before writing code)

**Commands**

| What | Command |
|---|---|
| Packages | **pnpm only** for JS. Agents **cannot install packages**: ask the owner (`pnpm add …`, `flutter pub add …`). |
| API type-check | `cd apps/api && node node_modules/typescript/bin/tsc --noEmit -p .` (the path in CLAUDE.md is wrong) |
| API description → Dart client | `pnpm api:docs` (writes `docs/api/openapi.json` and `apps/mobile/lib/services/api/generated/*`); then `pnpm api:check` (no breaking change against `origin/main`) |
| Mobile code generation | `cd apps/mobile && dart run build_runner build --delete-conflicting-outputs --force-jit` (`--force-jit` is required) |
| Mobile checks | `flutter analyze` (expected: only 2 warnings in `lib/constants/oc_env.dart`, the owner's edit — **don't touch it**) and `flutter test` (198 tests pass today) |
| End-to-end | `flutter test integration_test -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001`, dev API started with `MAIL_TEST=on` (codes read from `GET /docs/test-mail`) |

**Never** test against the real `.env` database (use a scratch MongoDB on 127.0.0.1). **Never** print or use the
git remote URL (it holds a token). Don't commit, push or deploy; the owner does. When giving the owner commit
commands, give plain commands with no co-author line.

**Mobile layout** (`apps/mobile/lib/`)

- `app/app.dart` — the one place for routes, services, dialogs (generated `app.locator.dart`, `app.router.dart`).
- `services/` — all logic:
  - `api_service.dart` + `api/generated/` — the generated client (never edit generated files; change
    `apps/api/src/api-docs/*.ts` and run `pnpm api:docs`).
  - `chat_service.dart` — the chat state for screens (reactive). **Database first**: every message that comes
    (stream, sync, older pages, groups, help chats) is written to the phone's database, which announces the rooms
    that changed (`MessageRepository.changes`); ChatService reads those rooms back and only then tells the screens.
    Lists are saved before the screen is told. Tests wait with `settled()`. `sync_service.dart` — send queue + `sync` pull.
  - `db/oc_database.dart` (Drift, `schemaVersion` 3: messages, outbox, profiles, key_values, hidden_messages,
    e2ee_store, e2ee_plain) and `db/oc_repositories.dart` — only services use them.
  - `session_service.dart`, `device_service.dart`, `security_service.dart`, `deep_link_service.dart` — sign-in.
  - `e2ee_service.dart` + `e2ee/` — encryption (§5.A).
- `ui/views/<screen>/<screen>_view.dart` + `_viewmodel.dart`; shared widgets in `ui/widgets/common/` (`widgets.dart`).
- `ui/common/oc_form_model.dart` — base of form view models (`submit`, `keep`, `serverErrors`, `notice`).
- Tests: `test/helpers/oc_test_services.dart` (`setUpServices` = every real service with a fake server /
  navigation / stream / in-memory database). New services must be registered there too.

**Adding a database change**: raise `schemaVersion`, add the step in `migration.onUpgrade`, add a migration test
(see the v1 → v2 test in `test/services/local_first_test.dart`), regenerate.

## 4. Done in the last sessions (uncommitted)

See `docs/PROGRESS.md` (2026-12-15 entries) for detail.

- Step 3: Drift database, send queue with opIds, sync engine, reconciliation by id + `up`, delete for me / for
  everyone, settings through the queue.
- Step 5: code sign-in screens (A4, A4c, A4p, A5 name step, A4t team), `DeviceService`, `SecurityService`
  (refuse a code asked elsewhere, signed out when replaced), `DeepLinkService` + Android App Links / iOS Associated
  Domains (host = build setting), Security screen (J10) + two-step password page (J10b). The old password /
  sign-up / reset screens were deleted.
- E2EE: A1–A10 done and tested (212 mobile tests); only **A11** (two real phones after deploy) is left.
  - A2: the database file is encrypted. SQLCipher is used in the background isolate too. A file from an older build
    is encrypted once. A file that can't be opened is deleted (the server rebuilds it). With no SQLCipher in the
    build, nothing is written to disk.
  - A8: an "End-to-end encrypted" switch when creating a group (request / invite, not public; preview off);
    "Encrypted group" in group info and settings; the member list is fetched again when the group changes.
  - A9: sealed messages are forwarded by the phone, marked `fwd` inside the envelope.
  - The first iOS / Android build should confirm SQLCipher links: look for "the chat file is now encrypted" or
    "SQLCipher missing" in the log.

---

## 5. Task list

### A. End-to-end encryption (in progress — finish this first)

**Already written** (compiles; all 198 tests pass; **no E2EE test yet, never run on a phone**):

- `lib/services/db/oc_database.dart` v3: tables `e2ee_store` (keys, sessions, sender keys, identities, flags) and
  `e2ee_plain` (sealed messages opened, by `<id>:<digest>`); wiped on sign-out. `E2eeRepository`,
  `OutboxRepository.patch`.
- `lib/services/e2ee/oc_signal_store.dart` — Signal stores on the database (a number for each device: address
  `(uid, 1)`; trust on first use; a different identity later = "security code changed").
- `lib/services/e2ee/oc_sealed.dart` — `OcEnvelope` (what a sealed message says: text, sticker, image / voice with
  url, key, sha, size) and `OcFileCrypto` (AES-256-GCM per file, SHA-256).
- `lib/services/e2ee_service.dart` — keys (identity, signed pre-key, 100 pre-keys, top-up on `keysLow`), sealing
  (`sealQueued`, `sealEdit`; sealed form kept in the queue row so a retry sends the same bytes), opening (`show`:
  in order, once, kept; waits for a group key from `inbox`), group sender keys (`inbox-send` to each member; new
  key when someone left), `keyChanged` handling, security codes (`securityCode`, `seenCode`, `setVerified`,
  `codeChanged`), attachment download → check SHA → decrypt into the app folder (`file://` URL).
- Wiring: `SyncService._call` seals messages and edits; `ChatService.messages()` returns `E2eeService.show(m)`;
  start after `hello` (`_afterHello`), stop on sign-out; `report` sends `plain`; edit of a sealed message carries
  `sealedTo`. Registered in `app.dart` and the test helper (default fake: nobody has keys).
- API description: `send` (`cipher`, `file`), `edit` (`cipher`), `report` (`plain`), `room-create` (`e2ee`), `sync`
  (`stories`, `inbox`, `keyChanged`, `calls`); Dart client regenerated; `api:check` ok.

**To do, in this order:**

- [x] **A1. Fix the database packages (blocker — ask the owner).** `sqlcipher_flutter_libs 0.7.0+eol` is an
      **empty placeholder** (it only works with `sqlite3` 3.x, which Stacked's generator blocks), and
      `sqlite3_flutter_libs` was removed — so **Android has no SQLite library now** and the app would fail to open
      its database on a phone. Ask the owner to run in `apps/mobile`:
      `flutter pub add "sqlcipher_flutter_libs:^0.6.8"` (dry run confirmed it resolves to 0.6.8 with `sqlite3`
      2.9.4). Then check `pubspec.lock` shows 0.6.8.
- [x] **A2. Encrypt the database (SQLCipher).** In `oc_database.dart` `_open()`: on Android call
      `applyWorkaroundToOpenSqlCipherOnOldAndroidVersions()` and `open.overrideFor(OperatingSystem.android,
      openCipherOnAndroid)` (package `sqlcipher_flutter_libs` + `sqlite3/open.dart`); create a random 32-byte key
      once, keep it in secure storage (new `OcStorageKeys.dbKey`), and run `PRAGMA key = "x'<hex>'"` in
      `NativeDatabase.createInBackground(file, setup: (db) { … })` before anything else; check
      `PRAGMA cipher_version` is not empty (else refuse to continue: log + use an in-memory database). **Migrate an
      existing plain file** (users of the current build): if the file opens without a key, `ATTACH` an encrypted
      copy and `SELECT sqlcipher_export('enc')`, then swap files; if that fails, delete the file (the server has
      everything; a `hello` rebuilds it). Tests keep `NativeDatabase.memory()`. iOS: SQLCipher replaces the system
      SQLite — check no other plugin links `sqlite3` (CocoaPods warning) and that the iOS build runs.
- [x] **A3. Texts.** Add to `strings.ts` (en + fr) and `test/fixtures/config_en.json`: `e2ee.opening` ("Opening
      this message…"), `e2ee.cantRead` ("This message can't be read on this phone."), plus the UI texts of A6–A9
      (security code screen, "Messages are end-to-end encrypted", "X's security code changed", "Encrypted group",
      "Forwarded from the phone").
- [x] **A4. Tests of the service** (new `test/services/e2ee_test.dart`). Make two members in one test (two
      `E2eeService`s over two in-memory databases, a fake server that stores uploaded keys and hands bundles /
      relays `send` and `inbox`). Cover: keys uploaded once (identity, signed pre-key, 100 pre-keys); a private
      message sealed (`cipher.t` = `pre` then `msg`, `text` ""), opened on the other side, kept (opened once even
      after restart); an attachment encrypted, SHA checked, decrypted; a retry sends the same sealed bytes; an
      edit re-sealed; the other side without keys → plain; a group: sender key boxes to each member, `skm`
      opened, a message arriving before its key waits and opens after `inbox`, a member removed → new key;
      `keyChanged` → new session + "code changed"; the security code is the same on both phones; a damaged
      cipher → "can't read"; `report` sends `plain`; sign-out wipes the keys; database v2 → v3 migration.
- [x] **A5. Key generation off the main thread.** Making 100 pre-keys in pure Dart blocks the UI for a moment at
      first sign-in (seen in tests: timers delayed). Generate them in an isolate (`Isolate.run`, return serialized
      records) and upload in the background.
- [x] **A6. Attachments on screen.** Opened attachments are `file://` URLs. Today `OcPhotoView`
      (`ui/widgets/common/oc_message_parts.dart`) treats a non-`http` URL as "still sending" and the picture viewer
      and `MediaService.savePhoto` use `Image.network` / `http.get` — make them accept `file://` (`Image.file`,
      read bytes). Voice (`just_audio`) already plays `file://`. While an attachment downloads, show the blurred
      placeholder (no thumb is sent inside the envelope yet — consider adding a tiny `thumb` to `OcSealedFile`).
- [x] **A7. Conversation UI** (V2 look, shared widgets, no new style): a line at the top "Messages are end-to-end
      encrypted" when `E2eeService.sealedChat(room)` (call `check(uid)` on opening a private chat); a system line
      "Ben's security code changed" while `codeChanged(uid)`; the person card / chat info gets **"Security code"**
      → new page showing `securityCode()` in 12 groups of 5, "Mark as verified" (`setVerified`), and
      `seenCode()` when opened. Lock icon in the chat list row of sealed chats.
- [x] **A8. Encrypted groups.** Group form (`ui/views/group_form/`): an "End-to-end encrypted" switch shown only
      when creating a **group** with join = request / invite and visibility ≠ public (forces preview off; can't be
      changed later); `RoomService` passes `e2ee: true` to `room-create`. Group info shows "Encrypted group". Join
      / leave / remove refreshes `E2eeService._members` (call a new `E2eeService.membersChanged(room)` from
      `ChatService.refreshGroups`).
- [x] **A9. Forwarding sealed messages.** The server refuses to forward them (`e2ee.err.forward`). In
      `ChatService.forward`: for a sealed message, send a new message per target through the send queue (text /
      sticker as is; attachment re-encrypted from `E2eeService.fileBytes(url)`), marked forwarded.
- [x] **A10. Docs.** `docs/CHAT-MOBILE-API.md` §8.12 (phone side: envelope format, AES-GCM file format
      nonce‖ciphertext‖tag, address `(uid, 1)`, sender key per `room` id `g:<id>`), `docs/MOBILE-APP-DESIGN.md` §7
      (e2ee services), `docs/ENCRYPTION.md` (add a section: server-side text encryption vs. E2EE), PROGRESS entry.
- [ ] **A11. Check before calling it done:** two real phones (or two simulators) after deploy: private chat
      text / photo / voice both ways, offline send then online, edit, reply quoting a sealed message, encrypted
      group of 3, a member leaves, sign in on a new phone → "security code changed" on the other side, report.

### B. Owner actions waiting (remind the owner; don't do them)

Looked at on the live server on 2026-12-30: deployed, texts and the 16 terms seeded in both languages, `/privacy` and `/delete-account` open, Android's link file filled in.

- [ ] **First: calls and messages don't reach a closed app.** The Firebase file and Google's and Apple's keys are missing (the live server says
      `"native":[]`). Steps: `docs/NOTIFICATIONS.md`, "Calls that ring when the app is closed".
- [ ] Back office → Site settings → **Who runs TalkBie** (still empty: the policy says only "the TalkBie team").
- [ ] `APPLE_APP_ID=CNRD25AWR9.com.talkbie.app` in the website's settings (Apple's link file is empty: the link of the sign-in email doesn't open the iPhone app).
- [ ] Build again for Google Play: the bundle of 15:42 (1.0.3+4) still has the toasts.
- [ ] The stores: pictures and texts (`apps/mobile/store/`), forms and the reviewers' note (`docs/STORE-FORMS.md`), sign in once with each review address.
- [ ] Keys, when wanted: `KLIPY_KEY` (GIFs), `GOOGLE_TRANSLATE_KEY` (the store text names Google Translate: take the line out without it).
- [ ] Try it on real phones (A11 and every "Left" below); open `ios/Runner.xcworkspace` once for signing.

### C. After E2EE (each: read the server section first, foundations first, tests, docs)

- [ ] **C1. Push on the phone** (written, `PushService`; never tried for real: the keys are missing, see B): FCM / APNs token → `push-subscribe`; a push = run
      `SyncService.run()`; never show sealed text in a notification ("New message").
- [x] **C2. Stories** (CHAT-MOBILE-API §8.13, chat-rebuilding §11): new Drift tables, "waiting to publish" in the
      send queue, audiences (contacts / chosen / except), 24 h expiry, hide / mute, encrypted stories (story key
      via `inbox-send kind: story`).
- [x] **C3. Calls** (§8.14): 1-to-1 voice + video over WebRTC (needs a package — ask the owner), signalling
      events, history, TURN credentials from the server.
- [x] **C4. Encrypted backup** (§8.15, 2026-12-27): `BackupService`, Settings → Chat backup, offered after sign-in. Left: try it between two real phones.
- [x] **C4b. Small daily features** (2026-12-27): drafts, mark as unread, clear chat, pinned messages, select several, voice speed, link previews. Members may send links in accepted private chats (owner, 2026-12-27). Left: try on real phones. Next: hide last seen / read receipts, then app lock.
- [x] **C4c. Last seen and read receipts** (2026-12-27): `privacy` call, Settings → Privacy. Left: try with two real phones.
- [x] **C4d. App lock** (2026-12-28): Face ID / fingerprint / passcode (`local_auth`), Settings → Privacy. Left: try on a real
  iPhone and a real Android phone (Android 12 or older too: hidden picture in the recent apps works another way there).
- [x] **C4e. Disappearing messages and view-once photos** (2026-12-28): `chat-timer`, `once-open`, `ExpiryService`. Left: try with two
  real phones (Android screenshots blocked, the timer while offline, a photo opened on a bad connection).
- [x] **C4f. Reply from a notification** (2026-12-28): `NoticeService`, `Notices.kt`, `Notices.swift`. Left: nothing arrives before the
  Firebase files, the Apple push key and Xcode's "Push Notifications" capability are there (C1); then try on real phones: app
  open, in the background and closed; phone locked; app lock on; no network; a channel (no Reply); opening the app while
  a reply is being sent.
- [x] **C4g. Share into TalkBie from other apps** (2026-12-28): `ShareService`, `ShareView`, `Shares.kt`, `Shares.swift`, the `TalkBieShare` extension.
  Left: try it on phones; open Xcode once to register the extension for signing.
- [x] **C4h. Polls** (2026-12-28, API §8.19): `apps/api/src/chat/polls.ts`, `OcPoll`, `OcPollCard`, `PollNewView`, `PollVotesView`.
  Left: try it on phones. Possible later: closing a poll, a poll with hidden voters.
- [x] **C4i. Send a location or a contact** (2026-12-28, API §8.20): `apps/api/src/chat/cards.ts`, `OcPlace`, `PlaceService`, `Places.kt`, `Places.swift`,
  `PlaceSendView`, `ContactPickView`. Left: try it on phones; the stores' privacy forms (owner). The map in the bubble, any place under a pin, search (2026-12-31): `maps.ts`, `OcMap`, `PlaceViewView`.
  Before many people use it: a map service with a plan in `MAP_TILES_URL` (owner). Possible later: live location, a list of places nearby.
- [x] **C4j. Storage used per chat** (2026-12-28): `SpaceService`, `SpaceRepository`, `RoomSpaceView`, `OcShareBar`. Settings → Data and storage: chats by size,
  free the files of a chat (they come back on a tap). Never removes files of saved messages, or files the server no longer has.
- [x] **C4k. Group calls** (2026-12-29): voice and video in a group, 8 people, 4 cameras, phone to phone. Server `src/chat/group-calls.ts`
  (`gcall-*`, §8.21); app `GroupCallService`, `OcGroupEngine`, `GroupCallView`, `OcLiveCallBar`. Not tried on phones yet (needs three).
  2027-01-02: who starts a call ends it for everybody; people can be added to a one-to-one call, which becomes a call without a group
  (`call-add`, `GroupCallService.takeOver`, `CallAddView`). Try on three phones: no break in the sound when somebody is added, and the camera.
- [x] **C4l. Calls in the background on Android** (2026-12-29): `CallService.kt` (foreground service, type microphone, notice "Ongoing call" with
  Hang up and a timer), told by `OcCallScreen.notice`; `LiveService.hold` keeps the stream open during a call (iPhone too). Left: try it on real
  phones (Home, screen off, TalkBie swiped away; one-to-one and group); Google Play's foreground service declaration (owner).
- [x] **C4m. A second device** (2026-12-29, API §8.11 "Linked devices", ENCRYPTION §9c): server `src/chat/devices.ts`; app `DevicesService`, `OcLinked`,
  `SignInDevicesView`, `LinkWaitingView`, `LinkApproveView`, Security. Left: try it on two real devices with one account, and with a contact
  on an old app version. **Deploy the server before the new app.** Not part of it: TalkBie on a computer.
- [x] **C4n. GIFs** (2026-12-29, API §8.22): server `src/chat/gifs.ts`; app `OcGif`, `GifService`, `OcGifView`, `GifTray`. Off until the server has a
  `KLIPY_KEY`. Left (owner): the key and its Production access, KLIPY in the privacy policy; then try it against the real KLIPY.
- [x] **C4o. Emoji** (2026-12-29): `EmojiService`, `EmojiTray` (chat and stories). Since 2026-12-30 also any emoji as a reaction (the + in the menu of a
  message and under a story, server `src/chat/emoji.ts`) and on a photo; one picker for all, `showEmojiSheet`. **Deploy the server before the app**: an old server refuses new reactions.
- [x] **C4p. Motion on every page** (2026-12-29): `OcSections` in `OcPage` and the pieces in MOBILE-APP-DESIGN §4.6; a guard test for new pages.
- [x] **C4q. Voice messages as text** (2026-12-29, ENCRYPTION §9e): `VoiceTextService`, `VoiceText.swift`, `VoiceText.kt`, `VoiceLangView`. On the phone only. To try on real phones.
- [x] **C4r. The website's bubble shapes** (2026-12-29): `oc_bubble_style.dart` (10 shapes).
- [x] **C4s. No toasts at all** (owner's rule; over a chat 2026-12-29, everywhere 2026-12-30): `PageNoteService`, `OcPageNotes`, `OcNoteLine`; guard tests.
- [x] **C4t. Wallpapers** (2026-12-30): for all chats or one; my photo, the team's, 6 patterns, 12 colours, darken. `WallpaperService`, `WallPicker`, `OcWall`. On the phone only (not in the backup).
- [x] **C4u. Motion that felt wrong** (2026-12-30, MOBILE-APP-DESIGN §4.6): measured frame by frame, fixed in the shared parts, guarded by `motion_feel_test.dart`.
- [x] **C4v. The website's 8 chat themes and its fonts** (2026-12-30, CHAT-MOBILE-SCREENS F5–F8): for all chats or one; 13 fonts, all in the app. The back office's "Chat theme" page sets the
      Navy theme's colours, pattern and bubbles (`navyTheme()` → `config.theme` → `OcChatTheme.team`).
- [x] **C4w. Translated messages, J9** (2026-12-30, API §8.23, ENCRYPTION §9f): server `src/chat/translate.ts`; app `TranslateService`, `OcLocalLang`, `TranslateLangView`,
  `Translate.swift`, `Translate.kt`. Google is off until the server has a `GOOGLE_TRANSLATE_KEY`. Left: try on real phones and against the real Google. A whole chat by itself: built
  (2026-12-30, a switch per chat). Not built: voice messages' words, polls.
- [x] **C5. Videos and documents, progress, viewer** (2026-12-30, §8.17, screens C9): sent, shown and opened, also encrypted; every file says
      how far it is; one viewer slides through the chat's photos and videos. GIFs too, and each of several photos says which it is ("2 of 4").
      Left: try on real phones.
- [ ] **C6. Later, planned on its own:** move to `sqlite3` 3.x (needs `stacked_generator` 2.x, pre-release; both
      `*_flutter_libs` packages are end-of-life).

## 6. Known gaps to keep in mind

- **The phone's own backup (Google, iCloud), found 2027-01-02:** the stuck start on Android after a restore and the saved messages in plain text are fixed (PROGRESS 2027-01-02 (7), (8)). Left, the owner decides:
  - **iPhone:** the keys in the keychain are not marked "this device only", so an encrypted computer backup can take them to another iPhone. And they can't be read while
    the phone is locked: the app now waits instead of taking them for lost, but the plugin may delete one it *writes* then. To do: "after first unlock, this device only". Not tried.
- A sealed message forwarded into a **plain** chat (a public group) is sent as plain text and isn't marked
  "Forwarded" for the others (the server's `send` has no such flag; only the envelope carries `fwd`).
- A sealed attachment not yet downloaded on this phone can't be forwarded ("fwd.err.media").

- The sealed **reply quote** shows the quoted text only if this phone opened that message.
- A sealed message I sent **from another phone** (before signing in here) can't be read here unless a backup is
  restored (C4) or this device was linked and the other phone still has it.
- Old app versions without keys get plain private messages (server accepts both); encrypted groups refuse them
  (`e2ee.err.sealedOnly`).
- Search in a conversation finds sealed messages only once opened (they are kept opened on the phone).
