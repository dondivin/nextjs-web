# OddsClub — progress log & checklist

Update this file at the end of every work session (newest log entry at the bottom).

## Phase 1 — Clone with zero loss (parity checklist)
- [x] Docs + prototype exported into repo (`docs/`, `design/prototype/`)
- [x] Payload schema: languages, translations, partners, matches, site-settings, chat-settings, users roles, B2 storage (written, awaiting owner run)
- [x] Seed script with all prototype content (en + fr strings, 4 partners with exact colours, 6 sample matches) — `pnpm seed`
- [x] i18n layer (`src/i18n/data.ts` getDictionary/loadSite, `rich.tsx`, `/[locale]` route, `/` redirect, `src/proxy.ts` sets x-oc-locale for <html lang>)
- [x] site.css copied verbatim → `src/site/styles/site.css`
- [x] Markup: nav, hero (partner switcher, outlined word, drag zone, headline, promo, ticker), features (4 callouts + dots), join (3 steps + code card), board (lounge CTA, sport tabs, matches), footer
- [x] Markup: messenger, context menu, rules sheet, theme sheet, toast, back-to-top, canvas
- [x] Engine: boot + Lenis + ScrollTrigger + headline intro
- [x] Engine: partners (switch, pill stretch, hash `#b-id`, CSS var tween, copy code)
- [x] Engine: feature callouts + nav state + back-to-top ring
- [x] Engine: matches board + sport tabs + ticker
- [x] Engine: 3D phone (poses desktop/mobile slot, intro, pointer tilt, feature flips, brand flip + wordmark reveal, settle safety net)
- [x] Engine: drag phone to switch partner
- [x] Engine: chat UI (rooms, header, convo, reactions, replies, context menu, rules gate, slow mode, themes, morph open/close)
- [x] Chat backend (phase 5 work pulled forward so the clone has a working chat) — see session 5
- [ ] Owner verifies desktop / tablet / phone parity against the prototype

## Phase 2–6
See `docs/HANDOFF.md` §4.

## Log
### 2026-11-24
- Project scaffolded by the owner with `create-payload-app` (blank, MongoDB, pnpm). Extra deps added: storage-s3, three, gsap, lenis, motion, dayjs, @floating-ui/dom, socket.io(+client, unused), tsx, @types/three.
- Exported prototype to `design/prototype/oddsclub-prototype.html`; wrote `docs/HANDOFF.md`, `docs/ARCHITECTURE.md`, this file.

### 2026-11-24 (session 2)
- Phase 1a code written: schema (collections Users/Languages/Translations/Partners/Matches, globals site-settings/chat-settings, `fields/localizedText.ts`, `access/`),
  B2 storage via storage-s3 (enabled only when B2_* env vars are set), seed script, i18n data layer, `Site.tsx` markup, `site/engine/engine.ts` (single-file faithful port, `// @ts-nocheck`), site.css.
- All UI strings: `src/i18n/strings.ts` (en + fr, ~215 keys) → seeded into `translations`. Engine uses `S(key, vars)`; markup uses `t()/rich()`.
- three 0.187 port: `THREE.ColorManagement.enabled = false` + light intensities × π to match r128 look.
- Chat backend is a stub (`site/engine/chatBackend.ts`) → chat opens and shows "not available" gate. **Next: phase 1b = real chat backend** (members auth, messages, SSE, presence, moderation) implementing the same adapter interface.
- tsc passes (before `generate:types`). Owner must run: `pnpm generate:types`, `pnpm seed`, `pnpm dev`, then report errors.
- Not done yet: language switcher UI (phase 4), back-office polish (colour picker/preview, translation grid — phase 3).

### 2026-11-24 (session 2, later)
- Owner reported partners/themes missing: `pnpm seed` had never populated the DB (0 partners, 0 translations).
- Fix: seed moved to `src/seed/seed.ts` as `seed(payload)`; it now runs automatically in `payload.config.ts → onInit` on every server start
  (idempotent, adds only what's missing; disable with `OC_AUTO_SEED=false`). `pnpm seed` still works (CLI wrapper `src/seed/index.ts`).

### 2026-11-24 (session 3) — custom back office
- Owner asked for a “fully custom” professional back office. Priorities: 1) chat moderation 2) translations grid 3) partner theme editor 4) dashboard — all four built.
- Payload admin moved: `src/app/(payload)/cms` + `routes.admin = '/cms'`. New back office: `src/app/(backoffice)/` (own root layout, `backoffice.css` = Tailwind v4 + shadcn tokens, brand green accent, light/dark).
- Files: `src/backoffice/{lib/server.ts (auth helpers, run()), lib/partner-schema.ts (zod + contrast), actions/*.ts (server actions), views/*.tsx, components/{data-table,page-header,empty-state}.tsx, components/ui/* (shadcn)}`.
- Pages: `/admin/login` (also creates the first owner), `/admin` dashboard (KPIs, 14-day chat chart, attention list, matches, translation coverage), `/admin/moderation` (reports grouped by message → keep / remove / mute 1h–forever / ban; messages with room filter + remove/restore; members with role + mute/ban), `/admin/translations` (grid of all languages, save on blur, placeholder check, missing filter, coverage cards, CSV import/export, add language, languages sheet), `/admin/partners` (cards, live toggle, add partner copying a theme) and `/admin/partners/[id]` (details, offer + per-language texts, 14 colour pickers, WCAG contrast warnings, live preview).
- New chat collections (data for moderation; live chat API still to build): `members` (auth), `chat-messages`, `chat-reports` in `src/collections/chat/`.
- Gotchas: shadcn CLI wrote `from "cn"` → fixed to `@/backoffice/lib/utils`. TanStack Table installed as v9 → use `/legacy` entry. postcss config must stay the plain object form (dynamic require made Turbopack bundle lightningcss).
- Still linking to `/cms` for: Matches, Site settings, Chat settings, Team accounts. Next: custom pages for those, then phase 1b live chat API + SSE.

### 2026-11-24 (session 3, later) — mobile/tablet phone animation
- Owner: on phone/tablet it looked like more than one mockup. Cause: the mobile scroll path glued the phone to the hero (it left the top of the screen) and then a "second" phone rose from the bottom into the features.
- Fix: one continuous path on every screen size (same timeline as desktop: phone stays on screen and spins from the hero pose into the features pose; hero text scrolls over it).
- Portrait tablets (≤1100px wide, portrait) now use the stacked phone layout too: CSS `@media (max-width:760px), (max-width:1100px) and (orientation:portrait)` and the same query in the engine (`MQ`). The old tablet landscape block is limited to `orientation:landscape`.
- Mobile features pose lowered (y 0.4) so the phone doesn't touch the section title.

### 2026-11-24 (session 3, later) — features scroll feedback
- Owner: scrolling slowly through the features, the phone didn't react until it suddenly flipped.
- Added scroll-linked anticipation: within each feature the phone gradually turns (up to ~0.62 rad, eased) and grows slightly as you near the next one; the flip continues from that angle (tease is folded into `O.flip` in `onFeatureChange`, so no jumps forwards or backwards). Engine: `featureLocal`, `paintProgress`, `teaseFor`, `O.tease`.
- Progress UI: the active callout's green rule and the active dot become progress bars (`--p` 0..1 set by the engine; CSS appended at the end of site.css). Mobile dots centred so the back-to-top button doesn't cover them.
- Follow-up (owner: "it only reacts a bit, it doesn't rotate"): replaced the small anticipation turn + timed flip with a fully
  scroll-driven spin. Each feature: phone faces you for the first 42% of its scroll range (`FACE`), then turns a full 360° in step
  with the scroll; the screen swaps while the back faces you (`Math.round(O.sa / TURN)`), so the next screen arrives as the next
  callout appears. Scrolling back turns it back. State: `O.sa` (smoothed toward the scroll target in `frame()`), `spinPart()`.

### 2026-11-24 (session 4) — phone continues to the bottom of the site
- Owner: the phone should reach the bottom of the site, **behind the content**, and only react to scroll (no docking, no layout changes, no scroll hijacking).
- Removed the features "exit" timeline (phone flying up + canvas hidden). Below the features the phone stays where the features left it
  and turns one full 360° per section, linearly with the scroll (Join → promo screen, Matchday → odds screen, footer → live screen;
  screen swaps while its back faces you). Engine: `tailPose()` used in `frame()`; lean fades out over the first section.
- Layering: `.join/.board/footer` now `z-index:auto` so their backgrounds paint under the phone canvas (z 3); their `.wrap` is z 4 above it.
- An intermediate "dock into slots" version was built and rejected by the owner (it changed the layout) — fully reverted.
- Follow-up: the phone fades (down to ~40% opacity) as the footer scrolls into view (canvas opacity in `frame()`).
- Follow-up: back-to-top (and nav anchor links) made the phone spin through every turn in ~1.5s. Now `window.__phoneJump(ms)` holds the
  phone still (and its screen) during the programmatic scroll, then it glides into the live pose by the shortest turn (0.9s ease-out).
  Wheel / touch / key input during the jump cancels the hold.

### 2026-11-24 (session 5) — live chat backend
- Owner decisions: fans sign in with **email + password** (Payload auth on `members`); the **partner team / moderators are back-office
  users** (`users` with role moderator or owner). Signed in at /admin = staff in the site chat (same `payload-token` cookie).
- Server (`src/chat/`): `hub.ts` (in-process SSE hub on globalThis: clients, presence, slow-mode clock), `data.ts` (wire format, profiles,
  mute list, report counts, staff thread list, current agent, match mapper), `service.ts` (viewer context, hello snapshot, server-side
  message rules, actions, sign-up/in), `hooks.ts` (Payload afterChange hooks on chat-messages / members / chat-reports / matches → live events,
  so back-office actions also update open chats instantly).
- Routes: `GET /chat-api/stream?locale=` (SSE; `hello` then deltas: msg, peers, mod, access, reports, myReports, thread, agent, profiles, matches)
  and `POST /chat-api/<action>` JSON only: send, react, report, remove, mute, rules, presence, seen, thread, profiles, signup, login, logout.
- Browser: `site/engine/chatBackend.ts` is now the real adapter (same interface as the stub) + the sign-in / sign-up / account sheet
  (`#authSheet`, account button `#chatAccount` in the chat sidebar). New strings `auth.*`, `chat.err.*` (en + fr; seeded on next start).
- Schema: chat-messages `staffAuthor` (users), `clientId`, `reply.by`; users `chatLastSeenAt`; members `maxLoginAttempts` 8 / `lockTime` 10 min.
- **Security fix**: members `role`/`status`/`mutedUntil`/`moderationNote` were only protected on update → a public `POST /api/members`
  could create a moderator. Now moderator-only on create too (verified: request with role=moderator is saved as fan).
- Tested end to end (API + browser) with a throwaway account, then deleted it: rules gate, slow mode, link rule, reactions live,
  reports, DM privacy (other visitors never receive direct chats), logout, sign-in sheet errors, posting from the UI.
- Note: `pnpm payload run <script>` exits without running the script on this machine (likely why `pnpm seed` never filled the DB).
  Workaround: `node --env-file=.env --import tsx <script>`. The auto-seed on server start is unaffected.
- Limits / next: single server process (Redis pub/sub needed before running several instances); no password reset or email
  verification yet (needs an email service); staff DM list is built from the latest 2000 direct messages.

### 2026-11-24 (session 5, later) — forgot password without email
- Owner: "forgot password" requests go to the back office and the team lets the fan reset.
- Flow: sign-in sheet → "Forgot password?" → email + optional message → `password-resets` doc (status pending). The browser keeps
  `{id, token}` in localStorage (`oc_pw_reset`); only the SHA-256 of the token is stored. Staff approve/decline at **/admin/resets**
  (sidebar badge + dashboard notice). Once approved, that browser's Sign in opens "Choose a new password" (48 h); saving sets the
  password, unlocks the account, marks the request done and signs the fan in. Staff never see or send a password.
- API: `forgot`, `reset-status`, `reset` (in `src/chat/service.ts`). Limits: 3 requests per email per 24 h; a new request replaces the
  previous open one; pending requests expire after 7 days. Same answer whether or not the email has an account (the team sees it).
- Tested end to end in the browser (approval simulated directly in the DB — no back-office login available), then cleaned up.
  Owner to check: /admin/resets page with a moderator login.

### 2026-11-24 (session 5, later) — usernames + avatars (fans and staff)
- Fans: sign-up now asks for a **username** (2–24 letters/numbers; unique ignoring case via `members.nameKey`; can't copy a team
  member's name or the site agent name; banned words refused) and an **avatar**: upload a photo or keep the random gradient
  (pre-picked, "Shuffle colours"). No choice → random gradient right away (also enforced in a `beforeChange` hook).
  Fans can change both later: account sheet → "Edit profile".
- Staff: **/admin/profile** ("My chat profile" in the sidebar + account menu): chat name, photo or gradient, live preview. Saved
  through a server action (`serverActions.bodySizeLimit` raised to 6 MB in next.config.ts — restart `pnpm dev` once).
- Photos: re-encoded server-side with sharp to 256×256 WebP (strips EXIF/GPS, rejects non-images, 5 MB max), stored in `media`
  (B2 when configured); the replaced photo is deleted. Moderators: Moderation → Members → "Remove profile photo".
- Gradients are stored in one strict CSS format (`src/chat/gradient.ts`, validated by regex) and drawn as the avatar background;
  the first colour is the name colour. Profile changes (fans and staff) are pushed live to open chats.
- Tested: sign-up with shuffle + photo, photo shown in account sheet, edit profile (rename + remove photo), another visitor sees the
  gradient avatar, duplicate/staff names refused, CSS injection in gradient ignored, fake image rejected. Test data cleaned up.
  Not tested (no back-office login here): /admin/profile save and "Remove profile photo".

### 2026-11-24 (session 5, later) — Cloudflare R2 instead of Backblaze B2
- Owner chose Cloudflare. Uploads now go to **R2** when `R2_ACCOUNT_ID`, `R2_BUCKET`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` are set
  (endpoint `https://<account>.r2.cloudflarestorage.com`, region `auto`). Optional `R2_PUBLIC_URL` (bucket custom domain) → image URLs
  point straight at Cloudflare's CDN (`disablePayloadAccessControl` + `generateFileURL`); without it files stream through
  `/api/media/file/…`. B2 variables removed (.env.example updated). No R2 credentials yet → still local `./media`; not yet tested against R2.
- If Cloudflare also proxies the site: SSE works (20 s heartbeat < Cloudflare's 100 s idle limit; responses are `no-cache`), but add a
  Cache Rule "bypass cache" for `/chat-api/*` and `/admin*`, and use SSL mode Full (strict).

### 2026-11-24 (session 5, later) — back-office "Forgot your password?"
- The login link pointed to Payload's own `/cms/forgot` (other UI, and it emails a link — no email service → only printed to the console).
- Now `/admin/forgot` (same look as the login): request (email + optional message) → **an owner** approves on Password resets
  (team requests show a "Team account" badge; moderators don't see them and can't approve them, also enforced in the collection
  access and in `decideReset`; an owner can't approve a reset of their own account) → the same browser sets a new password
  and is signed in. Actions: `src/backoffice/actions/staff-reset.ts`; `password-resets.kind` = member | staff, `user` relation.
- Tested in the browser up to "Waiting for an owner" (state kept after reload). Creating a test moderator account to test approval +
  new password was blocked by the permission system → **owner to test end to end** (see the summary given in chat).
- Single-owner case: an owner who forgets their own password can't be approved by anyone else → recovery must happen on the server.

### 2026-11-24 (session 5, later) — server recovery command
- `pnpm admin:reset-password` (`src/scripts/reset-password.ts`), run on the server from the project folder (reads `.env`).
  Owner rule: **only the main admin** (the oldest back-office account = the first one created) can be reset from the server;
  every other account must use "Forgot your password?" + owner approval. No args → shows the main admin; `<email>` (hidden prompt,
  typed twice) or `<email> --generate`. Unlocks it, keeps/restores its owner role, cancels open reset requests for it.
- `pnpm seed` fixed: it used `payload run`, which exits without running anything here → now `node --env-file-if-exists=.env --import tsx`.
- Deployment note: the Docker runner image is Next "standalone" (no source / tsx), so run these commands from a project checkout
  on the VPS (or a one-off container built from the `builder` stage). Also: next.config.ts has no `output: 'standalone'` yet, which
  the Dockerfile needs — fix when we set up the VPS.
- Main admin protection (`src/collections/Users.ts`, `mainAdminId()`): the oldest `users` account can't be deleted (beforeDelete),
  always keeps the owner role, and only the main admin themself — or the server command (`context.mainAdminRecovery`) — can change
  its email or password (beforeValidate, which runs before Payload applies a password). Reset requests for the main admin can't be
  approved in the back office (`decideReset`; badge "Main admin" + disabled Approve on /admin/resets).
  Verified with 10 hook cases called directly (no database writes): all as expected.

### 2026-11-24 (session 5, later) — last Payload screens replaced in the back office
- New custom pages (same shadcn style): **/admin/matches** (table, on/off switch, add/edit side sheet, delete), **/admin/settings/site**
  (site name, default partner, team name in the chat, helpline + company line per language), **/admin/settings/chat** (slow mode,
  max length, house rules with icon + per-language title/text, add/remove/reorder, banned words one per line), **/admin/team**
  (everyone sees the list; owners add people → temporary password shown once, change roles, delete; main admin + yourself
  protected), **/admin/account** (name, email, new password; current password required for email/password, re-signs in).
- Server actions: `actions/content.ts` (matches, site, chat — chat settings cache cleared on save), `actions/team.ts`;
  schemas `lib/forms.ts`; per-language input `components/localized-input.tsx`; option lists moved to `src/lib/options.ts`.
- Sidebar/menu/dashboard no longer link to /cms, except **Raw data editor** (owners only).
- Verified: type-check, every page compiles and redirects signed-out visitors to the login. **Not yet seen signed in** (no
  back-office login available to Claude) → owner to click through and report.
- Fix: "Encountered a script tag while rendering React component" (React 19.2 dev warning) came from next-themes 0.4.6 (latest),
  which renders its anti-flash <script> from a client component. Replaced by `backoffice/components/theme-provider.tsx` (own
  light/dark/system context, same localStorage key `theme`) + `themeInitScript` inlined in <head> by the server layout.
  Verified: no console errors on /admin/login, dark mode applied before first paint. `next-themes` is no longer imported
  (can be removed with `pnpm remove next-themes`).
- Fix: /admin/settings/chat (and /site) returned 500 — `fillLanguages()` lived in a 'use client' file and was called from the
  server page. Moved to `backoffice/lib/localized.ts`. Same class of bug: `themeInitScript` was exported from the 'use client'
  theme provider (server got a client reference, not the string) → moved to `backoffice/lib/theme-script.ts` (+ fixed a
  template slip that made it read the wrong localStorage key). Rule: **server pages/layouts may only import components and
  types from 'use client' files — helpers/constants go in a plain module** (a scan found no other case).
  Verified: served HTML has the right script; with all app JS blocked the page still turns dark; no console errors on
  /admin/login → /admin/forgot → /admin/login → /en.
- Layout: Chat profile, Site settings, Chat settings and My account were capped at max-w-2xl/3xl (narrow column, empty right side).
  Now full width like the partner editor: Chat profile = form + sticky preview (room message + fan's direct-chat header),
  Save in the page header (enabled when something changed); Site settings = General | Footer side by side; Chat settings =
  house rules main column + sticky side column (Limits, Banned words); My account = Profile | Sign-in. Below xl/lg they stack.
  Rule for new back-office pages: no max-w on the page; use `grid xl:grid-cols-[minmax(0,1fr)_380-400px]` or 2 columns.

### 2026-11-24 (session 5, later) — language switcher + language icons; chat picture fix
- Bug: picture messages disappeared after sending/reload — the browser adapter's `view()` dropped the `image` field when
  mapping server messages. Fixed (server + file serving were fine). Verified as an anonymous visitor: picture shown, viewer opens.
- `languages.icon` (media): uploaded in Translations → **Add language** (optional icon) and **Languages** panel (click the icon
  to change, "remove icon"). `storeLanguageIcon()` turns SVG/PNG/JPG (≤ 2 MB) into a 128×128 WebP (SVG rasterised → no script kept).
  Icons also shown in the translations grid headers.
- Site: `src/site/LanguageSwitcher.tsx` in the nav (Site's `languageSwitcher` slot): current icon + code; menu of enabled languages
  (icon, native name, code, check); keyboard (arrows / Escape), click outside closes; picking sets cookie `oc_locale` (read by "/")
  and opens `/<code>#same-section`. Hidden with one language; no icon → code in a circle. Narrow phones: nav fits on one line
  in en + fr at 360/390 px. Verified in the browser (switch en → fr, "/" remembers fr, SVG flag test added then removed).

### 2026-11-24 (session 5, later) — platform logo + SEO
- Site settings → **Brand & search** (back office): **logo** (SVG/PNG/JPG → 512×512 PNG), optional **link-preview image**
  (→ 1200×630 JPG; otherwise generated from the logo), **search description** per language. Live previews (top bar, tab, Google
  result, shared link). Images save immediately (`setBrandImage`), description with the form.
- Logo used in: site nav + chat sidebar (`BrandMark logoUrl`), back-office sidebar / login / forgot (`BrandLogo`), site name too.
- Derived images (`src/lib/brand-images.ts`, cached per logo): `/brand/icon/{16,32,48,180,192,512}`, `/favicon.ico` (fixes the 404),
  `/brand/og`. Default lightning mark when no logo.
- SEO on `/[locale]`: metadataBase, title, description, canonical, hreflang alternates + x-default, Open Graph + Twitter card with
  the share image, icons, theme-color, JSON-LD (Organization with logo, WebSite). `/robots.txt` (blocks /admin, /cms, /api, /chat-api)
  and `/sitemap.xml` (all enabled languages with hreflang).
- **Production must set `NEXT_PUBLIC_SERVER_URL`** (e.g. https://oddsclub.example) — share images, canonical URLs, sitemap and
  structured data are absolute and currently fall back to http://localhost:3000. After launch: submit /sitemap.xml in Google Search Console.
- Verified with a temporary test logo (then removed): nav, chat sidebar, login, favicon, generated share image all switched.

### 2026-11-24 (session 6) — first-screen person picture
- Owner: big cut-out person picture (no background) on the first screen, managed in the back office. Choices: **left side, in front of
  the headline** (phone stays in front), **one picture for the whole site** (not per partner).
- `site-settings.heroImage` (media). Back office: Site settings → **First screen picture** (upload / replace / remove, desktop preview).
  `storeHeroImage()`: PNG/WebP/AVIF (JPG accepted), ≤ 10 MB, transparency kept (WebP with alpha), empty transparent margins trimmed,
  longest side ≤ 1800 px; reports whether the picture really is transparent → warning toast if it still has a background.
- Site: `<img class="hero-person">` in the hero (z 2: above headline, below the phone canvas z 3 and the intro/buttons z 4), bottom fades
  out (mask) so the intro text stays readable, rise-in on load (none with reduced motion). Phones / portrait tablets: starts under the
  partner bar, aligned with the phone slot, partly behind the phone. (A drop-shadow + mask drew a visible box → removed.)
- Verified with a temporary test figure (then removed) on desktop 1440, tablet 1024 portrait, phone 390; transparency check true for a
  cut-out PNG and false for a JPG with background.
- Back-to-top slowed down (owner): duration grows with distance, `min(3, 1.6 + scrollY/4500)` s (≈2.8 s from the bottom), with an
  ease-in-out curve (was a fixed 1.6 s with a fast start). The 3D phone hold (`__phoneJump`) uses the same duration.
- Hydration warning on `<html>` (`lang="fr"` vs `"en"` + class `translated-ltr`) = Chrome's page translation editing the tag before React
  loads, not a bug. Added `suppressHydrationWarning` on the public `<html>` (that element's attributes only). Translation stays allowed.

### 2026-11-24 (session 6, later) — people, online list, fan-to-fan private chats
- Explained to owner: the "football" rooms are the seeded sample matches (Example league) — real rooms; delete/disable them in
  /admin/matches. Previously the only private chat was fan ↔ partner team; nobody could search or start a conversation.
- Owner decisions: **fans → fans only if both agree** (request → accept / decline / block), staff can message any fan directly;
  **online list for everyone**.
- Server: `chat-requests` collection + `src/chat/pm.ts`; service `people` (username search, signed-in only), `chatRequest`
  (rules: accepted house rules, not muted; note ≤ 140 chars checked like messages; ≤ 10 open / 20 per day; 7 days after a decline;
  asking back = accepting), `chatRespond` (accept / decline / block / cancel / unblock); `send` with `pmTo` only for accepted pairs.
  Private rooms excluded from the public room list, REST read access and chat-image access; hooks send pm messages and request
  changes only to the two fans (each gets their own view; decline/block invisible to the other side).
- Browser: people panel in the chat sidebar (`#people`): chat requests (Accept / Decline / Block), "Online now" strip (staff first,
  MOD tag, +N guests), people results when searching (the room search now also finds people). Person card (`#personSheet`):
  request with optional note / waiting / accept / open chat / block / unblock; staff get "Message" (opens the fan's team thread);
  fans clicking staff get "Message the team". Engine: `pm:<uid>` rooms (waiting state + gate, typing, header block button),
  hooks `pms`, `pmMsgs`, `openChatWith`.
- Verified: API (12 checks incl. privacy: anonymous stream + public REST never see private messages; block stops messages and
  requests) and two browsers (request → card on the other side → accept → chat opens → message delivered). Test data removed.
  Not verified in a browser: the staff "Message" flow (no staff login available to Claude).

### 2026-11-24 (session 6, later) — sample matches removed
- Owner: no sample conversations. The 6 seeded sample matches (Example league…) are removed from `src/seed/seed.ts` (the seed used
  to re-add them whenever the matches table was empty) and deleted from the database (no messages/pictures were in their rooms).
  The chat now shows the lounge + private chats until real matches are added in /admin/matches.
- Chrome translation turned initials into words ("LU" → "READ", "NE" → "BORN"): team badges, avatar initials and scores are now
  marked `translate="no"` / `notranslate` (engine `el()` + people panel avatars). ("DIRECT" was the French LIVE label, not a bug.)

### 2026-11-24 (session 6, later) — no "Fan" label, chat survives a refresh
- "Fan" was a fallback name (profile not loaded yet) and a role label. Now: unknown names are fetched on demand (`fetchName`,
  '…' meanwhile), "Deleted account" when the account no longer exists, "Guest" for visitors; headers / person cards show
  Online now / Offline (staff: Partner team). Default wording "fans" → "members / the community" (en + fr); 14 untouched DB texts
  updated the same way (edited texts left alone).
- Refresh: private and team chats now have their own address (`#chat-pm-<id>`, `#chat-sup-<id>`, was a shared `#chat-dm` kept in
  memory) → a refresh reopens the same conversation once its data arrives (`CHAT.wantRoom`). Opening from a refresh / link shows
  the chat at once (no morph animation; the morph stays for taps). Staff can open a fan's team thread by address even before it
  has messages. Verified in the browser (refresh inside a private chat → same chat, opened instantly). Test data removed.

### 2026-11-24 (session 6, later) — groups & channels
- Owner decisions: **staff create/edit rooms**; two kinds: **group** (members post) and **channel** (only the team posts, members
  read + react); joining rules per room: **open** (anyone reads, one tap to join), **request** (visible, team approves),
  **invite** (hidden, invited people accept) + **auto-add new members** (and "Add all members" for existing accounts).
- Collections `chat-rooms`, `chat-room-members`; `src/chat/groups.ts` (visibility / read / post rules, `roomsFor`, `roomAccess`,
  `setMembership`). Service: snapshot `groups` + `gMsgs`, actions `groups` (refresh after a `groups` event), `group-join`,
  `group-leave`; `send` to `g:<id>` checked; signup auto-joins auto-add rooms. Hooks: group messages go to everyone for open rooms,
  else members + team only; any room/membership change → `groups` event (clients refetch). Public REST never returns `g:` messages.
- Back office: **/admin/groups** (list: kind, join rule, auto-add, members / waiting / invited, archived) + "New group or channel"
  sheet; **/admin/groups/[id]**: settings (shared `group-fields.tsx`), members with tabs Members / Waiting (accept, decline) /
  Invited, invite by username (or add directly), "Add all members", delete (room + memberships + messages). Nav: Community.
- Chat: rooms list after the lounge (icon, CHANNEL tag, status lines: invited / request sent / members only), header "Group ·
  N members", leave button, room rules in the pinned bar, gate with Join / Request to join / Cancel request / Join + Decline (invite),
  "Members only" placeholder, "No announcements yet" for empty channels. Address `#chat-g-<id>` (survives a refresh).
- Ghost "online" people: closed tabs weren't always noticed. Now every chat sends a keep-alive each minute, the server drops
  connections silent for 150 s, and deleting an account closes its connections.
- Verified: API (visibility for anonymous / members, auto-add, channel posting refused, request → accepted → can post, invite →
  accept, invite-only messages never reach non-members / anonymous / public API, leave) and the browser (channel + request flow).
  Test rooms/accounts removed. Not verified signed in: the back-office pages (no staff login for Claude).

### 2026-11-24 (session 6, later) — the chat is a page
- Owner: no "sheet / dialog" opening animation; the chat should be a page. Now `/[locale]/chat` (room list) and
  `/[locale]/chat/<room>` (lounge, match id, support, g-<id>, pm-<id>, sup-<id>) — route `app/(frontend)/[locale]/chat/[[...room]]`
  renders the same site with the chat already open (`renderSite(locale, { room })` in `src/site/render-site.tsx`; chat pages are
  noindex). The engine navigates with history.pushState (`goChat`, `leaveChat`, `chatFromPath`, popstate): no morph, browser Back
  goes room → list → site and restores the site's scroll position; the close button / Escape do the same; tab title = room.
  The site behind is `inert` while the chat is open. Old `#chat…` links are converted to the new addresses (on load and in-page).
- Verified in the browser (desktop + phone): open from the nav, room, Back ×2 (scroll restored to 4800 px), direct load already
  open before scripts, close → /en, titles, old hash link.
- Browser translation turned OFF for the public site (`<html translate="no" class="notranslate">` + `<meta name="google"
  content="notranslate">`). Chrome translating /fr into English rewrote the page before React loaded (`<font>` wrappers, changed
  aria-labels) → "Hydration failed", React rebuilt the tree and the chat engine hit missing elements ("Cannot set properties of
  null" in updateLounge). The site's own language switcher replaces it. `updateLounge` is null-safe too.
- Chat picture viewer animated (owner: "grow bigger to full screen and return where it was"): a frame grows from the bubble's exact
  rect to the full-screen fit (bubble crop opens into the whole picture, corners round off, background fades in, bubble copy hidden),
  and closing (tap, ✕, Escape) shrinks it back into the re-measured bubble; if the bubble scrolled away it fades/scales out.
  Drag down/up to close (follows the finger, background fades; < 110 px springs back). Reduced motion: instant. Resize-aware.
  Verified: frame measured at bubble → 694×582 → 817×685 → 859×720 and back to the bubble; drag-to-close.

### 2026-11-24/25 (session 6, later) — member roles: groups & channels made from the chat
- Owner: "in the chat we can create group or channel based on the rights the account's role has → more roles in the back office".
  Choices: custom roles; the room owner edits name/description/rules, manages members, names co-admins, archives/deletes; join
  rules same as the team's (open / request / invite).
- New collection `member-roles` (rights: create groups, create channels, max rooms owned, send pictures, private chats, show badge;
  colour; one default). Seed creates a default "Member" role (private chats on, nothing else). `members.role` select replaced by
  `memberRole`. `chat-rooms.owner` (member) and `chat-room-members.admin` (co-admin) added.
- Server: rights resolved per connection (`permsOf`, cached 30 s; the team has everything). `hello` carries `perms`. New actions
  `room-create` (rights per kind, limit on *active* rooms owned), `room-update`, `room-remove` (archive / delete; owner or team),
  `room-members`, `room-member` (invite / accept / decline / remove / admin / unadmin — co-admin changes owner-only; the owner can't
  be removed). Channels: owner + co-admins post. Pictures: team, own team chat, or role "send pictures" (not in private chats).
  Chat requests need "private chats". Role or member-role change → `rolesChanged` event → that chat reconnects with the new rights.
- Back office: **/admin/roles** (table + editor sheet, badge preview; deleting a role moves its members to the default role),
  role picker in Moderation → Members, groups list shows "Made by", room page shows Owner / Co-admin and Make / Remove admin.
- Chat: "+" button in the sidebar (only when the role allows), room sheet (#roomSheet) with Settings (name, description, kind
  limited by rights, who can join, rules, Archive / Delete for the owner) and Members (invite by username, accept / decline
  requests, co-admins, remove, cancel invites); gear in the room header for owner / co-admins / team; role badge (role colour) next
  to names; member-owned channels say "Only the admins of this channel post here"; "1 member" singular.
- Verified via API: rights per role (default role refused, limit reached, wrong kind refused), request → accept, co-admin posting
  in a channel, co-admin can't change admins or the kind, only the owner archives. Browser: create sheet + limit error, gear,
  Members tab (Owner / Co-admin labels), badge seen by another member, co-admin gets the gear, default role has no "+", archive →
  back to the lounge. The create → invite run in the browser was cut short (dev server stopped); test data removed.
- Not verified: live `rolesChanged` from the back office (needs a staff login), back-office roles pages signed in.

### 2026-11-25 — no "fan" / league framing
- Owner: the site is a betting-affiliate platform (partner codes, bonuses, odds, community chat), not a fan club; remove every
  "fan" and league-flavoured wording (listing matches and odds stays).
- Site texts (code seed + DB, hand-edited DB values left alone): room name placeholder "e.g. Bonus codes", responsible-play tip
  "Set your limit before you bet", ticker "Loading live odds" / "Odds board below", phone label "Live odds"; unused `chat.fan`
  deleted; `phone.fanChat` renamed `phone.communityChat`.
- Back office: every "fan(s)" → "member(s)" (dashboard, moderation fallback name, chat profile, site/chat settings, password
  resets, team-account roles, Payload field labels); match editor "Kick-off" → "Start time", league placeholder → "Competition";
  group name placeholder "e.g. VIP bonus group"; SEO description example rewritten around partner codes, odds and the chat.
- Code comments use "member" too. Audit of DB texts, partners, rooms, roles, matches and settings: no fan / league wording left.

### 2026-11-25 — first-screen picture per partner
- Owner: one person picture per partner instead of one for the whole site.
- `partners.heroImage` (media, same processing as the site picture: cut-out check, trim, WebP ≤ 1800 px). Site settings →
  First screen picture is now the default for partners without their own.
- Back office: partner page → "First screen picture" card (saved immediately, the default shows faded when empty; action
  `setPartnerHero`; deleting a partner deletes its picture). The uploader is shared: `src/backoffice/views/brand-image.tsx`
  (BrandImage + LogoMark, moved out of site-settings.tsx).
- Site: `EnginePartner.hero` + `EngineConfig.heroDefault`; the server renders the first partner's picture (the `<img>` is always
  there, hidden, when any picture exists). Switching partner: picture fades down, the new file is decoded first, then rises in;
  same file → nothing happens; no picture → hidden. Other partners' pictures preload when the visitor reaches the switcher.
- Verified in the browser with a temporary picture on 888STARZ: swap to it, back to the default on Melbet (fade measured), no
  errors; temporary picture removed.
- Follow-up (owner: "never just change it, smooth with motion"): real crossover instead of fade-out-then-in. The new picture is
  decoded first (old one stays, 4 s cap), then both overlap: the old drifts out (−46 px towards where you came from, scale .96,
  .55 s) while the new slides in from the side you switched towards (70 px, scale 1.04 → 1, 1.05 s expo-out). Direction follows
  the switcher order. Fast double switches cancel cleanly (no leftover copies). First load on another partner than the server's
  default: the picture stays invisible until the right file is loaded, then rises in (never shows the wrong person). Reduced
  motion: plain .45 s crossfade. Pictures preload when the page is idle (and on reaching the switcher), so switches start at once.
  Verified frame by frame both directions, fast switching, first load; temporary picture removed.
- Correction (owner): (1) no fallback — a partner without its own picture shows no person. The Site settings "First screen
  picture" card is gone (global field kept hidden so old data isn't lost; `heroDefault` / `Brand.hero` removed); its preview
  moved to the partner page, drawn in the partner's colours. (2) The sideways slide + scale was not wanted: back to the original
  vertical motion — old picture sinks 24 px and fades (.38 s), new one rises 40 px → 0 with the page-opening curve
  cubic-bezier(.16,1,.3,1) over 1.3 s, slight overlap so there's no empty moment, file decoded first (Web Animations API).
  Verified with the real pictures (1xBet, 888STARZ, Melbet, Betwinner) and "New partner" (none → picture sinks out, nothing shown).
- Follow-up (owner: "too quick; horizontal, from the side the partner is on"): sideways and unhurried. Picking a partner to the
  right (or → key, or dragging the phone to the left = next) brings the new picture in from the right while the old one drifts
  out to the left; the other way round for the left. Old: 110 px + fade over .9 s (ease-in-out). New: from 140 px, 1.6 s soft
  ease-out cubic-bezier(.22,.61,.36,1), starts .18 s after, fully visible at 85 % of the move. Wrap-around follows the gesture,
  not the list order. Reduced motion: .6 s crossfade. Verified clicks both ways, arrow keys (wrap), phone drag both ways.
- Follow-up (owner: "make the motion and timings configurable — per partner"): `partners.heroMotion` {style slide | rise | fade,
  easing soft | smooth | expressive | linear, enterMs, exitMs, delayMs, distance}; it applies when the site switches TO that
  partner. Shared definitions + clamping + defaults in `src/lib/hero-motion.ts` (`heroMotionOf`, `heroMotionPlay`); the loader
  sends `EnginePartner.motion`; the engine's swapHero builds its keyframes from it (reduced motion still forces a short fade).
  Back office: partner page → First screen picture → "Switch animation" (style toggle, times in seconds, distance, easing,
  Default button, live preview playing the same keyframes "from left" / "from right", scaled to the preview). Saved with the
  partner form (zod limits: arrival 0.2–5 s, leaving 0.1–4 s, delay 0–2 s, distance 0–400 px).
  Verified on the site: Melbet set to Rise / 2 s / 80 px rose from below while Betwinner kept the default slide; reset after.
  Not verified: the back-office controls and preview signed in (no staff login for Claude).
- Follow-up (owner: "show it in the preview in real time, and the final result"): both previews now play the switch live.
  "Switch animation" preview replays by itself ~0.3 s after any setting changes, From left / From right, ▶ replay and a Loop
  switch (keeps replaying, alternating sides); capped at 560 px so settings + preview fit on screen. The sticky "Live preview"
  (mini site) now shows the partner's person in the hero — in front of the headline, behind the phone and buttons, like the
  site — and plays the same switch on changes (▶ replays). Shared: `src/backoffice/lib/hero-switch-play.ts` (keyframes, same as
  the engine, scaled to the preview width) and `use-hero-switch.ts` (auto-replay on real changes only, loop, direction).
  Verified on a temporary unauthenticated copy of the partner page (deleted after): changing Style and Arrival time replayed
  both previews; Loop; no console errors.

### 2026-11-25 — feature section pacing + no screen cut after "back to top"
- Owner (phone screenshot): too much scroll before the phone starts turning in the features section and before the last
  progress bar fills; after "back to top" the phone screen changed instantly.
- Pacing: the hold before each turn was 42 % of a feature's scroll → 16 % on phones, 26 % on desktop (`FACE()`); the section
  splits into 4 features + a short end hold (`FEAT_UNITS` 4.15, was 4.4 with the last feature stretched ×1.4), so the last bar
  fills before the section ends; phones: `.features` 330vh (was 420vh). Measured at 390×844: turning starts ≈0.15 screen into
  the section, one feature ≈0.77 screen, last bar full ≈0.1 screen before the end.
- Screen changes never cut while the phone faces you: `wantScreen()` swaps directly only when the back/edge faces you (as during
  scroll turns); otherwise `turnToScreen()` turns the phone once and swaps at the half turn. Used after back-to-top / nav jumps
  (waits for the jump and the settle blend), and for the feature / tail screens. Verified: back to top from the odds board →
  arrives, settles, one 1.25 s turn, home screen; no console errors.
- Follow-up (owner: "still too much scroll; the last one must rotate too"): `.features` 330vh desktop / 260vh phones (≈2.3
  screens of scroll on both, was 3.2), hold before each turn 8 % phones / 14 % desktop, `FEAT_UNITS` 4.08. The 4th feature now
  turns once as well (4 turns in all; after the section the target stays at 4 turns, so nothing unwinds). Measured at 390×844:
  ≈0.56 screen per feature, turning starts right away, 4th turn completes as its bar fills; same 4.00 turns past the section
  on desktop and phone.
- Owner idea (phones): "instead of rotating in the same place, make the phone rotate and go down to the next part" — the
  features section on phones (same query as the 3D phone: ≤760px or portrait ≤1100px) is no longer pinned. The 4 callouts are
  stacked blocks in reading order (0-3), each with an empty slot (`--fslot` 56svh) at its top for the phone, text below.
  Engine: `flowInfo()` finds the block being left and the travel progress; the phone rides up with that block, then glides
  DOWN to the next block's slot while turning once (smoothstep, `flowEase`), landing facing you with the new screen as that
  block reaches the rest line (`FLOW_R` 35 % of the screen); after the last block it rests there and the tail behaviour
  continues (3 turns in the section, no extra spin). `poseB()` on phones = the first block's slot, and the hero's smoothed
  scroll pose is blended into the block pose over the end of that animation, so nothing jumps. Text and title sit above the
  canvas on phones (z 4), so the gliding phone passes behind the words. All blocks are visible; each plays its reveal once;
  dots hidden. Desktop and landscape tablets keep the pinned version (verified: sticky, 4 turns).
  Verified at 390×844: phone centre rides 295 → ~210 px, glides down to ~380 px turning, settles at 295; turns 0→1→2→3; no
  console errors over a full-page scroll.
- Follow-up (owner: "keep the same rhythm when scrolling fast"): the phone's scroll turn no longer follows the scroll 1:1.
  `steady()` eases after the target with a speed limit: max one turn per 0.8 s (`SPIN_SEC`), a little faster when several
  turns are owed (+35 % per extra turn) so a hard flick catches up in ~2 s instead of spinning on; screens still change at
  the half turns. Used for the features spin (desktop + phones), the turn per section below the features (`tailU`, its screen
  follows the smoothed value) and the phone's place in the phone layout (`flowY`: eased, ≤ 2.4 screens/s). During back-to-top /
  nav jumps it just follows (the phone is held still then), so nothing is owed afterwards.
  Measured: normal flick → steady 1.25 turns/s; flick of 3 turns → ~2 turns/s easing to 1.25, done in ~2 s, no jumps; desktop same.
- Follow-up (owner: "from section 2 it only rotates vertically; at the start it moves in all angles"): scroll turns are no longer
  a flat spin around the vertical axis. Mid-turn the phone also tips (rx), leans (rz) and drifts sideways (x), peaking at the
  half turn and back to 0 when facing; the mix changes every turn (`TUMBLE`, 5 variants, cycling; sideways drift ×0.45 on
  phones). Phones: each stop also has its own resting angle, alternating sides (`STANCE`, ry ±0.24–0.30 with a small rz),
  blended in from the hero (× the hand-over factor), so it never stands flat. Desktop keeps its lean towards the active callout.
  Applies to the features and to the turns below them. Verified visually (rest angles alternate, diagonal tumble mid-turn),
  no console errors on phone or desktop.

### 2026-11-25 — sheets scroll with the mouse wheel
- Owner: the "New group or channel" sheet could not be scrolled. Cause: Lenis (page smooth scroll) took every wheel event, so
  scrollable boxes inside the page didn't scroll. Lenis now runs with `allowNestedScroll: true` and `prevent` for `.sheet`,
  `.sheet-wrap` and `#messenger`, so every sheet (room, auth, rules, theme, person) and the chat scroll natively; the page keeps
  its smooth scroll. Verified: wheel over a tall room sheet scrolled it (0 → 1000 px), the page still smooth-scrolls.
- The new-room intro said "up to ∞ rooms" for team accounts: the team now gets `rooms.newIntroTeam` (no limit sentence).

### 2026-11-25 — the Community lounge is managed in the back office
- Owner: "Communauté" (the chat's main room / title) wasn't managed anywhere. The lounge is a built-in room (not a chat-rooms
  doc); its texts only existed as translation keys. Now: Chat settings global → `lounge` group {chatTitle, name, subtitle,
  description (all per language), postBy everyone | team}.
- Back office: Groups & channels starts with a "Community lounge · Built-in" entry → `/admin/groups/lounge` (moderators):
  chat title (the big "Communauté" at the top of the chat + tab), lounge name, subtitle, description (empty = default wording,
  shown as grey placeholders per language), who can post, live preview (room list + header). Action `saveLounge`.
  `LocalizedInput` gained `placeholders` (per language) and `optional` (no "missing" dot).
- Site: `loadSite` swaps in the texts written for that language (`chat.title`, `chat.lounge`, `chat.loungeSub`, `lounge.info`,
  `chat.loungeHint`); team-only lounge → subtitle "Announcements · the team posts" unless one is written, members get the gate
  "Only the team posts in the lounge. You can react to messages." and the server refuses their messages (`chat.err.loungeTeam`).
- Verified: French override shown in /fr only (English kept default), member blocked in team-only mode (API + gate), editor
  rendered on a temporary unauthenticated copy (deleted). Test data reset, test account removed.
- Image viewer: the full-size picture kept 12 px rounded corners. Now it opens from the bubble's own radius to 0 (square)
  at full size, also after a window resize; corners round again only while it shrinks back / is dragged away. Verified:
  radius 12 → 5 → 1.7 → 0 px during the opening, 0 at full size.

### 2026-11-25 — Members: every registered account in one place
- Owner: no menu to see all registered accounts and manage them (ban, delete, demote/promote, reset password…). The only list
  was a tab inside Moderation (mute/ban/role).
- New nav item **Members** (Community, `/admin/members`, moderators): stats (accounts, online now, new this week, muted or
  banned), search by username / e-mail, filters (All / Online / Active / Muted / Banned, by role), columns member (avatar,
  online dot) · role picker (promote / demote) · status · messages · last seen ("Online now" from the live hub) · joined;
  row menu: open profile, unmute / lift ban, mute (1 h · 24 h · 7 days · until unmuted), ban (confirm), reset password,
  remove photo, delete account.
- Member page `/admin/members/[id]`: header (status, role badge, online / last seen, joined) with Reset password · Ban / Lift
  ban · Delete; Account (username, e-mail, private team note → `saveMemberDetails`, same username rules as sign-up, unique,
  team names reserved), Role (with its rights spelled out), Posting (unmute / mute durations), counters (messages, reports,
  rooms made), groups & channels (owner / co-admin / member / asked / invited), private chats (with whom, status; messages stay
  private), last 30 public messages with Remove / Restore, house-rules acceptance, banner when a reset request is open.
- `src/backoffice/actions/members.ts`: `setTemporaryPassword` (12-character code shown once to copy; settles open reset
  requests), `deleteMemberAccount` (type the username to confirm; optionally deletes their messages, otherwise they stay as
  "Deleted account"; removes memberships, chat requests, reset requests; rooms they owned become team rooms; photo removed).
  Shared dialogs in `member-dialogs.tsx`. Moderation → Members tab now points to the new page.
- Verified: list + member page rendered on temporary unauthenticated copies (deleted), filters work; the password update logs
  in with the new password and rejects the old one; the delete steps leave nothing behind. Test accounts removed. Not verified
  signed in (no staff login for Claude): the buttons themselves.

### 2026-11-25 — delivered / read receipts
- Owner: messages didn't show whether they reached the other person or were read. One-to-one chats (member ↔ member private
  chats, member ↔ team direct chat) now show WhatsApp-style ticks on your own messages: clock = sending · ✓ = sent (saved) ·
  ✓✓ = delivered (reached the other side's device) · ✓✓ in the theme's tick colour = seen. Lounge / match rooms / groups keep
  the single ✓ (read receipts with many readers would be noise). Sent / delivered ticks use the muted time colour.
- New collection `chat-receipts` (one doc per stored room + reader: `delivered` / `read` message timestamps, only moving
  forward; reader = member id, or 'team' — any team member counts for the team side). Action `receipt` (batched items
  {room, kind delivered|read, ts}; private chats must be accepted); the other side gets a live `receipt` event; `hello`
  carries the receipts that matter to the viewer.
- Browser: the adapter reports delivered for everything loaded on connect, for live messages and for team threads when
  loaded; the engine reports read while a one-to-one conversation is actually on screen (tab visible, chat open, conversation
  showing on phones; also on tab focus). Deleting an account removes its receipts.
- Verified live with two accounts: A writes while B is away → "Sent" (✓); B opens the site → "Delivered" (✓✓); B opens the
  conversation → "Seen" (✓✓ coloured). Not verified: the team side of a direct chat (no staff login for Claude); same code path.
  Test accounts and their receipts removed.
- Follow-up (owner: "no real time; sometimes I can send, sometimes not; why the 5-second countdown?"):
  - The countdown was slow mode (Chat settings → Limits, 5 s). The browser applied it to everyone, the team included, and in
    one-to-one chats; the "same text again within 2 minutes" rule did too. Now: the team is never slowed or blocked by the
    browser's anti-spam rules (matches the server); slow mode and the repeat rule only apply to members in shared rooms
    (lounge, match rooms, groups), never in private chats or the chat with the team (server too). Owner finds slow mode
    unnecessary → set to 0 (off) in the database and 0 is now the default everywhere; it can be turned back on in Chat settings.
  - Other "can't send" cause seen: the lounge is in "team only" mode (set from the Community lounge page).
  - Real time measured with two members: message arrives in ~0.1 s; ✓✓ Delivered ~0.4 s (other side has the site open, chat
    closed); Seen ~0.2 s when both are in the conversation, ~1.4 s after the other opens it (page load included). Receipt
    bundling delay cut from 0.6 s to 0.12 s (read) / 0.35 s (delivered). Pages opened before an update keep the old code until
    reloaded. Team side of the direct chat still untested (no staff login). Test accounts removed.
- Follow-up (owner: "Delivered and Seen look the same in the first theme; we can't see the status of our own messages"):
  measured every theme — Seen vs Delivered differed only by a little opacity (OddsClub, iMessage, Messenger, Signal) or not at
  all (Telegram, Discord), so the status was effectively invisible. Now per theme `--c-tick-dim` (✓ sent, ✓✓ delivered) and
  `--c-tick-read` (✓✓ seen): mint #7CF5B0 on the coloured bubbles (OddsClub, iMessage, Messenger, Signal), blue for WhatsApp
  (unchanged), green for Telegram and Discord, with grey / dimmed-white for the other states. Verified with one conversation
  holding all three states, photographed in all 8 themes. Shared rooms (lounge, match rooms, groups) still show only ✓.
- Follow-up (owner: "in groups: delivered when any member received it, seen when all members saw it; same in channels"):
  groups & channels now have receipts too. Only the room's members leave them (not visitors of an open group, not the team);
  stored per member in `chat-receipts` (room 'g:<id>'), broadcast live to the room's members + the team; `hello` carries the
  current members' positions for the rooms the viewer is in (the team: all rooms). On our own messages: ✓ sent · ✓✓ delivered
  = at least one other member's device received it · ✓✓ coloured "Seen by everyone" = every other member saw it (member count
  from the room, minus ourselves when we are a member). Joined rooms report delivered on connect / when their messages load /
  live, and read while on screen. Lounge and match rooms keep ✓ (no member list).
  Verified live with a 3-member group: A posts → Sent; B opens the site → Delivered (0.2 s); B reads, C not → still Delivered;
  C opens the group → Seen by everyone. Test group and accounts removed.
- Follow-up (owner screenshot of the room list: "nothing tells you if the message you sent was sent, delivered or seen"):
  the room list now shows the status of OUR last message in front of "You: …" (clock sending · ✓ sent · ✓✓ delivered ·
  ✓✓ coloured seen), like WhatsApp; lounge / match rooms show ✓. One shared `tickState(room, message)` + `tickIcon()` feed both
  the conversation and the list, so they always agree; receipts re-render the list live. List "seen" colour per theme
  (`--c-list-read`: readable on each sidebar — blue for WhatsApp / iMessage / Messenger / Signal, green for Telegram / Discord,
  mint for OddsClub). Verified: list row went Sent → Delivered → Seen live; photographed in OddsClub and WhatsApp.
- Follow-up (owner: "the status only shows after I open the conversation"): reproduced as a member → list showed the status
  live, after reload and on a phone without opening anything. The owner is the team: a member's thread isn't loaded for the
  team until opened, so its list row is built from the thread summary — and those summaries were excluded from the status.
  Now the summary's last-message time is used, so team threads show ✓ / ✓✓ / ✓✓ seen in the list before opening (receipts
  for team threads already come with `hello` and live). Not verified signed in as the team (no staff login for Claude).

### 2026-11-25 — voice messages, pictures on demand, media clean-up
- **Pictures on demand** (owner: "don't load images directly, it takes resources: thumbnail first + download button, keep it
  in cache, let users save it"). At upload the server also makes a ~200-byte blurred preview (`chat-images.thumb`, 32 px
  WebP data URL) that travels inside the message with the file size. Others see the preview + "⬇ 30 KB"; a tap downloads
  the file once into Cache Storage ('oc-media-v1') and shows it from a blob URL — after a reload it appears from the cache
  with no request. Own pictures load automatically. Full-screen viewer: "Save" (share sheet on phones → Save image,
  download elsewhere). Old pictures without a preview show a neutral placeholder + the button.
- **Voice messages**: mic button while the box is empty → MediaRecorder (WebM/Opus, MP4/AAC on Safari, 32 kbps) with a
  recording bar (delete · red dot + timer · live waveform · send), auto-send at the maximum length, stops if the tab is
  hidden. Upload `/chat-api/voice` (multipart: file, duration, peaks) → new `chat-voice` collection (R2) → message
  `voice`. Allowed: the team; members in their chat with the team and in private chats; in shared rooms with the role right
  (renamed "Send pictures & voice messages"). Bubble: play / pause, 40-bar waveform (fills while playing, tap to jump),
  time; the file loads on first play and is cached. Previews / replies / team thread summaries say "Voice message".
  Audio-only WebM/MP4 are often detected as video/* → allowed too.
- **Media clean-up** (owner: "configured in the admin"): Chat settings → "Voice messages & media storage": longest voice
  message (default 120 s), delete pictures and voice messages after N days (default 0 = keep forever), what is stored now
  (count, size, oldest), "Run clean-up now". `src/chat/cleanup.ts`: runs a minute after the server starts and every 6 h
  (started with the chat stream), deletes files older than N days from R2 (via Payload) and marks their messages
  `mediaExpired` → "Photo expired" / "Voice message expired" in the chat. Profile photos, logos, partner pictures untouched.
  Private-chat pictures / voice: file access for members now includes private chats they belong to.
- Verified: lounge photo for a member → preview + "⬇ 30 KB", 0 downloads until tapped, 1 after, 0 after reload (cache),
  Save button; new upload carries a 200-byte preview; voice recorded in the browser (generated tone instead of a mic),
  received live by the other member with waveform 0:03, played to the end, sender saw "Seen"; clean-up limited to the test
  rooms deleted 1 picture + 1 voice (14 KB) and marked both messages expired; settings card rendered on a temporary copy
  (deleted). The owner's own voice message (11 s, WebM) was left untouched. Test accounts and their media removed.
  Not verified: playback of WebM voice notes on older iPhones (Safari 17.4+ plays WebM/Opus; older iOS may not).
- Follow-up (owner screenshots: voice bubble not centred; reactions bar + "⋯" menu behave inconsistently):
  - Voice bubble: grid — play button centred on the left (spanning both lines), waveform on top, length · time + ticks
    underneath (the time no longer sits on its own line below the player).
  - Message menu, one list of actions everywhere (`ctxItems`): Reply · Copy (only when there is text) · Save (pictures and
    voice messages) · Report · Mute (team) · Delete. Computer ("⋯", right-click, Enter): a small menu next to the button /
    pointer (`.ctx.lite`: no blur, no lifted copy, no second set of reactions — the hover bar has them). Phone (press and
    hold): the lifted message over the blurred background with reactions above and actions below. Closes on outside
    click/tap, Escape, scrolling the conversation, resize, changing room or any action. The hover bar hides while a menu is
    open and highlights our reaction.
  - Fixed: on phones the overlay closed again the moment the finger was lifted (the release counted as a tap on the
    background), and a long press could open it twice (our timer + the phone's own long-press event).
  - Verified: computer "⋯" → Reply/Copy/Report small menu, Escape closes; right-click on a voice note → Reply/Save/Delete,
    flips above near the bottom, outside click closes; phone long-press stays open after release, tap outside closes,
    voice note → Reply/Save/Delete. Test accounts removed.
- Correction (owner: "why did you remove the blur when we choose the menu; keep the emoji bar longer"): the small no-blur
  computer menu is gone — "⋯", right-click and Enter open the blurred overlay again (lifted message, reactions above, actions
  below), keeping the fixes (Copy only with text, Save for media, no double open / close-on-release on phones). The hover
  reactions bar now lingers ~0.6 s after the mouse leaves (visibility delayed, then fades) and the 6 px gap between message
  and bar counts as the bar, so moving to it never loses it. Verified: visible at +0.3 s, hidden by +1 s, stays when moving
  onto it; "⋯" → blurred overlay with 5 reactions, Escape closes.
- Follow-up (owner: "it eases in, but closing just disappears and the message pops back bluntly"): the lifted message lived
  inside the overlay, which was hidden in one frame on close, so its spring back was never seen; the real message then faded
  in from 0 (its own transition) → blink. Now closing plays the opening backwards: the overlay stays visible ('closing',
  no clicks) while the blur fades, reactions / actions shrink away and the lifted copy glides home (shadow fading); the
  real message takes over in the same frame without its fade as soon as the glide is visually home (|lift| < 0.006; safety
  net 0.7 s). Instant closes (room change) swap without the fade too; a new menu finishes a closing one at once.
  Measured per frame: glide −106 px → 0 in ~0.3 s, swap at 298 ms, 0 frames where the message is missing or faded.

### 2026-11-25 — who can see pictures & voice messages, per room
- Owner: rules for who sees media in the lounge (and can they save it). `src/chat/media-policy.ts`: per room `view`
  everyone · members (lounge: signed-in accounts; group: people who joined) · team · none (text only) + `save` (allowed or
  not). Lounge + match rooms: Chat settings → lounge.mediaView / mediaSave (Groups & channels → Community lounge → "Pictures &
  voice messages"); groups & channels: chat-rooms.mediaView / mediaSave (room page, shared `MediaFields`). Private chats and
  chats with the team: unchanged. The team always sees everything.
- Server-enforced: `lockWire` replaces media with `locked {kind, why: signin|group|team|none}` for viewers who may not see
  it (hello, group loads, live — the hook now sends each client its own variant), and `chat-images` / `chat-voice` file
  access uses `mediaReadWhere` (403 for others). Text-only rooms refuse picture / voice uploads (`chat.err.mediaOff`) and
  hide the picture / mic buttons. Saving off → `nosave`: no Save in the viewer or the menu, no right-click / long-press
  saving, no dragging (screenshots can't be blocked — said in the back office). Rule changes apply at once (lounge: open
  chats reconnect; group: its messages reload).
- Verified (lounge set to members-only, then also no saving; restored to everyone + saving after): visitor got locked
  photo + voice ("Sign in to see this photo" + Sign in button), the file URL answered 403 for the visitor and 200 for a
  member; member with saving off: picture shown, viewer without Save, menu Reply / Report only. Not verified signed in:
  the back-office controls (no staff login for Claude). Test account removed.

### 2026-11-25 — picture editor before sending + swipe to reply with a mouse
- Owner: "no way to preview / edit / crop a picture before sending like WhatsApp or Telegram; and swipe to reply".
- Picture editor (engine, `pe*`): picking a picture opens a full-screen editor — preview, Crop (free / square / 4:3 / 16:9,
  8 drag handles, move the frame, rule-of-thirds grid, dimmed outside), Rotate 90°, Flip, Draw (6 colours, thin / thick,
  smooth strokes), Undo (60 steps), Reset, caption field (pre-filled with the message box) and Send. All on a canvas in the
  browser: crop and strokes are kept in 0–1 coordinates of the rotated picture so rotating / flipping carries them along;
  the result is a JPEG (≤ 2560 px) that goes through the normal send (rules, upload, preview generation). Escape leaves a
  tool, then closes. Pictures the browser can't decode (e.g. HEIC outside Safari) fall back to the old direct attach.
  If sending fails, the edited picture and caption stay in the box for another try.
- Swipe to reply already worked with touch (verified: bubble follows the finger, reply starts). Now also with a mouse /
  trackpad: drag a message to the right (not from buttons, the picture or the voice player), no text selected while
  dragging; a plain click does nothing.
- Verified in the browser: crop square (481×481 frame) → rotate → red stroke → caption → arrived as a 695×695 picture with
  "Cropped, rotated, drawn"; mouse drag → reply bar, plain click → none. Test accounts and their messages removed.

### 2026-11-25 — stickers in the photo editor (team stickers + personal stickers)
- Owner: "add stickers and resize them; import our own stickers — personal ones only for their owner, and stickers managed
  in the admin for everyone".
- Editor (engine `pe*`): Stickers tool → tray in three sections: **My stickers** ("+" turns a picture into a personal sticker,
  saved on the account; ✕ deletes it), **Team stickers** (back office), **Emoji** (30). A sticker lands in the middle,
  selected: drag to move, round handle = resize + rotate (snaps to straight angles), mouse wheel resizes, ✕ / Delete removes,
  tap another to select it, tap the photo to deselect; touched sticker comes to the front. Stickers are kept like the
  drawing (0–1 of the rotated picture) so rotate / flip / undo / reset carry them; they are drawn into the exported JPEG.
- Team stickers: collection `stickers` (name, image → media, active, order); back office **Stickers** (Community): upload
  several (or drop), rename, show / hide, reorder, delete; processing `prepareSticker` (trims transparent margins, ≤ 512 px
  WebP with alpha). Sent to the site in `cfg.stickers`.
- Personal stickers: collection `member-stickers` (upload, R2) with read access = owner (+ team); chat-api `stickers` (list),
  multipart `sticker` (add, max 60 per account), `sticker-remove` (own only).
- Verified: team sticker trimmed 600×600 → 300×200; emoji moved / resized (361 px) / rotated, team + device stickers drawn into
  the exported picture (upload intercepted, nothing sent); member A: "+" saved and placed, still there after reload, ✕
  deletes; member B never sees A's sticker and gets 403 on its file (A: 200). Test sticker, accounts and files removed.

### 2026-11-25 — one reaction per person; swipe to reply both ways + trackpad
- Owner: "you can't react twice with different emojis — the new one must replace the current one; and swipe to reply".
- Reactions: the server keeps one reaction per person per message — choosing another emoji removes the previous one; tapping
  the current one removes it. (Already-stored double reactions stay until that person reacts again.)
- Swipe to reply now works either way (right like WhatsApp, left like Telegram) with a finger and a mouse drag, and with a
  two-finger trackpad swipe (horizontal wheel events; also blocks the browser's swipe-back navigation over a message). The
  reply icon appears on the side the message moves away from. Vertical scrolling over messages is unaffected.
- Verified: ⚽ then 🔥 on one message → only 🔥 stored and highlighted; trackpad right / left, mouse drag left, finger swipe
  left all opened the reply; vertical wheel did not. Test accounts removed.

### 2026-11-25 — replies: quotes were never saved; picture / voice quotes
- Owner: "a sent reply shows no preview, as if not attached; replying to a picture shows only text, no thumbnail".
- Root cause: the quoted message's id was stored as `reply.id`; Payload treats `id` inside a group as reserved and silently
  dropped it, so every stored reply lost its link and the chat hid the quote (since the beginning). Now `reply.msgId`
  (old `reply.id` still read if present). Replies sent before this fix have no link and stay without a quote.
- Quotes also remember what was quoted: `reply.kind` (photo | voice), `reply.thumb` (the picture's ~200-byte preview), `reply.dur`
  (voice length) — read by the server from the quoted message. The reply bar above the box and the quote in the bubble show
  📷 + caption (or "Photo") with the picture's thumbnail on the right (sharp when the original is already on the device), or
  🎤 "Voice message · 0:12". Viewers who may not see the room's media (room rule) don't get the quoted thumbnail.
- Verified: text reply in a private chat shows its quote (also after reload); reply to a voice note → 🎤 "Voice message · 0:02"
  in the bar and the quote; reply to a captioned picture (menu → Reply) → thumbnail + 📷 caption in the bar and the quote.
  Test accounts and their messages removed.
- Follow-up (owner: "closing the reply with ✕ dismisses the keyboard and the reply stays — a second tap is needed"): on
  phones the tap first blurred the text box, the keyboard closed, the layout jumped and the tap missed. ✕ on the reply bar
  and on the picture bar now act on the first touch (`tapKeepFocus`: pointerdown with preventDefault, so the box keeps
  focus and the keyboard stays open; click still works for keyboards). Verified with touch at 390 px: one tap → reply gone,
  text box still focused.

### 2026-11-25 — invite links, voice-record feedback, room sheet tab motion
- Owner: "animate the mic like stretching when recording starts, add start / stop sounds like WhatsApp, the room sheet has no
  motion between tabs, and where is the invite link — there are many ways to add members, you added only one".
- Invite links for groups and channels: `chat-rooms.inviteToken`. Chat room sheet → Members tab → "Invite link": create,
  Copy, Share (phone share sheet), New link (the old one stops working), Turn off. Back office: group editor → Invite link box
  (Copy / New link / Turn off). Opening `/<lang>/chat/join-<token>`: a signed-in member joins and lands in the room; a visitor
  is asked to sign in first and joins right after. Works even for invite-only rooms. Only the room's admins (and the team)
  see or change the link. Server: `roomInvite` / `roomJoinLink` (`/chat-api/room-invite`, `/chat-api/join-link`).
  The other ways stay: invite by username, join requests, open rooms, auto-add.
- Mic: the button squeezes and pops when tapped, the recording bar stretches open, the red dot pulses; short start / stop /
  cancel blips made with WebAudio (no sound files). Recording starts ~170 ms after the start sound so the sound isn't recorded.
- Room sheet tabs: the green pill slides between tabs and the content slides in from that side. It keeps going smoothly when
  the tab redraws on data arriving (members, invite link). Respects reduced motion.
- Verified: pill and pane slide both ways; A created a link, B opened it and landed in the room ("You joined …"); a visitor got
  the sign-in prompt; after "New link" the old link answers "This invite link doesn't work any more"; Turn off / create;
  mic press + bar animation, start sound, timer + waveform running, cancel sound. Test accounts and room removed.
- Follow-up (owner: "creating a new invite link opens a prompt instead of a dialog"): every "are you sure?" in the site chat
  used the browser's `window.confirm`. Now one themed dialog (`#confirmSheet`, engine `askConfirm(message, okLabel, danger)`,
  passed to the adapter as `h.confirm`): the question as the title, the rest as the explanation, the action's own word on the
  button (red for destructive ones, which also get focus on Cancel). Escape, the backdrop and Cancel say no; the room sheet
  underneath stays open. Used for: new link / turn off link, block, leave room, archive / delete room, remove member, delete
  a personal sticker. Verified at 1100 and 390 px (no browser dialogs left). Test account and room removed.
- Follow-up (owner: "the tab switcher is inconsistent when tapped, and after creating a new link it goes to the last tab
  twice"): the room sheet redraws on every data change (members loaded, link created / renewed…) and each redraw rebuilt
  the tab pill at zero width on the left, so it slid back to the tab again; a redraw during a tab switch restarted the slide.
  Now a redraw starts the pill exactly where it is (even mid-slide) and only glides if the tab changed; the scroll position
  is kept; opening the sheet starts clean. Verified by sampling the pill every 30 ms: open = still, tab switch = one glide,
  create / new link = no movement, rapid back-and-forth taps = smooth reversals, no jump. Test account and room removed.

### 2026-11-25 — groups made by the team: owner and member count
- Owner: "I don't see the owner of the group; I invited someone and it shows the invite; he sees one member when he should
  see two". "Les Agents" was made from the back office: such rooms have `createdBy` (a team account) and no member owner,
  and the team account is not stored as a membership, so the creator appeared nowhere and every count missed them.
- Now the creator of a team-made room is listed first in the room sheet's members, tagged Owner (no remove / admin buttons),
  and counts as a member everywhere: room list and header ("2 members"), back-office groups list. The group editor shows
  "Made by <name> (team)" instead of "Team room".
- An invited person stays under "Invited · waiting for their answer" (was just "Invited") until they accept the invite in
  their chat ("You're invited — tap to answer"); then they move to Members for everyone, live.
- Verified on the real room (read-only): Brillant now sees 2 members; the members list is divin don (owner, team) + Brillant.

### 2026-11-25 — group info for everyone; ticks in team-made groups
- Owner: "the one invited can see the group info, bio / description and members with their role, right? And make sure
  sent / delivered / seen are well implemented in groups".
- Group info sheet (`#groupSheet`): tap a group's name or picture in the chat header (a private chat's name opens the
  person's card). Anyone who can see the group — members, people invited, and anyone for open / ask-to-join rooms — sees the
  picture, name, "Group · N members", how people join (Anyone can join / Ask to join / Invite only), About (description),
  Room rules, and the members with their role (Owner, Admin, Team; "· You" on oneself; tap someone → their card).
  Actions: invited → Join / Decline; not a member → Join / Request to join / Cancel request; admins → Manage (opens the room
  settings); members → Leave (themed confirm). Pending requests and invites stay visible to admins only. Updates live.
  Server: `roomInfo` (`/chat-api/room-info`), allowed for whoever `roomAccess` lets see the room.
- Ticks in groups: Sent → Delivered (any other participant's device got it) → Seen by everyone (all have read it). Fixed for
  rooms made from the back office: the team account that made it is a participant (`teamCreatorOf`, `participantUids`):
  it counts in "everyone", leaves its own delivered / read receipts and gets the others' live; `isOwner` is true for it.
  (Before, counting it as a member would have made "Seen by everyone" impossible; other team accounts don't count.)
- Verified: invitee at 390 px saw bio, rules, members + Join / Decline; joined → 3 members live; owner saw Manage;
  co-admin tag shown. Ticks with 3 members: Sent (nobody online) → Delivered (B online elsewhere) → still Delivered after B
  read → Seen by everyone after C read, same in the room list and after reload. Team-made room (server script): 2 members,
  team creator = owner, its read receipt stored. Test accounts, room and messages removed.

### 2026-11-25 — sticker upload "Body exceeded 6mb limit"; one fixed sticker size
- Owner: error on Back office → Stickers upload (`Body exceeded 6mb limit`, 413) + "make them have a fixed size".
- Cause: the page sent the original pictures, all in one server-action request (limit 6 MB, next.config).
- Now the back office shrinks each picture in the browser (≤ 1024 px, WebP, transparency kept) and uploads them one per
  request with an "Uploading 3 / 8…" toast; failures are listed by file name. The chat does the same for personal stickers.
- Fixed size: every sticker (team and personal) is stored as a 512 × 512 transparent WebP — empty margins trimmed, the
  picture centred (`STICKER_PX`, `prepareSticker` fit contain). So all stickers have the same size in the tray and when
  placed in the photo editor. There were no stickers yet, so nothing to convert.
- Verified: server — 1600×400, 300×900, 64×64 and a 1800×1200 photo all → 512×512 WebP; browser — a 39.4 MB 4000×3000
  PNG went up as 448 KB and was stored as 512×512 through the real member sticker upload. Test account removed.
  (The back-office page itself was not clicked through: no team sign-in available to me; it type-checks.)
- Follow-up (owner: "is compressing right? a sticker can't exceed 500 KB, right?"): stored stickers are now capped at
  100 KB (`STICKER_MAX_BYTES`, like WhatsApp's static sticker limit): WebP quality steps down 90 → 20 until it fits, then
  a slight smoothing as a last resort; always 512 × 512. (The ≤ 1024 px file the browser sends is only for the upload.)
  Measured: transparent logo 17 KB, photo 84 KB, worst case (random noise with random transparency) 79 KB.

### 2026-11-25 — downloads show real progress (no spinner)
- Owner: "the download button spins instead of a progress circle".
- `mediaFetch(url, onProg, sizeHint)` now reads the response as a stream and reports the bytes received (total from
  Content-Length, else the size we know); several views of the same file share one download. `mediaAbort(url)` cancels.
- Picture: the "⬇ 30 KB" button turns into a ring that fills with the real progress, ✕ inside, and "4 KB / 30 KB";
  tap again cancels (back to "⬇ 30 KB", no error). A redraw mid-download keeps showing the progress. Screen readers hear
  "Downloading… 40%. Tap to cancel." (every 10 %). Voice notes: the same ring around the play button while it loads.
  The spinning / pulsing animations are gone.
- Verified with the connection slowed to 6 KB/s: ring and text rose steadily 0 → 5 → 10 … %, cancel half-way restored
  the button without an error, a full download showed the picture; voice ring 0 → 12 → 24 %. Test account removed.
- Follow-up (owner: "the same with voice messages"): a voice note not on this device shows a download arrow and
  "0:03 · 12 KB"; tapping it fills the ring around the button (✕ inside, "1 KB / 12 KB"), tap again cancels, then it plays.
  Our own voice notes and ones already cached show ▶ directly. Screen-reader label follows the progress.

### 2026-11-25 — sending pictures / voice: upload progress, no flicker; recording bar on phones
- Owner: "I don't see it uploading, it just disappears and appears with status Sent; and recording overflows on mobile".
- Flicker cause: the pending bubble (temporary id) was removed and a new bubble built when the server's copy (real id)
  arrived. Now the same bubble is kept and re-keyed (clientId → id). The local file is handed to the server's copy
  (`mediaAdopt`: no re-download of our own picture / voice, and it goes into the device cache).
- Upload progress: pictures and voice notes are sent with XHR upload progress (`upload()` in chatBackend). While sending:
  picture → the ring with ✕ and "45%" over it; voice → the ring around the play button with ✕. Tap ✕ to cancel (until
  100 %: once fully sent only the server's answer is left, so it can't come back as a ghost). A cancelled picture returns
  to the box with its caption; no error message on cancel.
- Recording bar: can't grow past the message box any more (min-width 0); the waveform scrolls inside.
- Rings drew as a small filled circle on the voice button (an older `.v-play .icon` rule won) — fixed with a more specific
  selector; also affected the voice download ring.
- Verified at 360 px with a fake microphone: after 12 s of recording the send button stays inside (301–343 of 360);
  slow upload (6 KB/s) → same bubble, ring 32 → 65 → 97 → 100 %, then "Sent" with the real id; cancel → bubble gone,
  no toast. Picture upload uses the same code but was not clicked through. Test accounts and messages removed.
- Follow-up (owner screenshot, wide screen: "why is it cut in half"): the recording waveform kept at most 48 bars (~240 px),
  so on a wide screen it covered only the right part of the bar. Now it holds as many bars as fit the bar's width (3 px +
  2 px gap, recomputed every tick, so resizing works): it starts as a full row of flat dots and the live level comes in
  from the right. Verified in the dark WhatsApp theme: 1610 px → 207 bars spanning the whole bar, 360 px → 29 bars,
  send button inside both times. Test account removed.

### 2026-11-25 — bubble style, chosen after the chat theme
- Owner: "let people also choose a preferred bubble; when we choose the theme it opens the bubble preference", then
  "these bubbles look almost identical".
- The theme sheet has two steps: picking a theme slides on to "Bubble style" (Back returns; a "Bubble style" button on
  step 1 opens it directly). Not offered for the Discord theme (no bubbles). Kept per device (`ps_bubble`).
- 8 styles, each clearly different, always in the theme's colours: Theme default · Classic (pointed tail at the top) ·
  Curl (curved tail at the bottom) · Pill (capsule) · Card (square + stripe on the speaker's side) · Outline (see-through
  with a border) · Comic (bold border + solid offset shadow) · Leaf (two sharp opposite corners). Each card is a mini chat
  in the chosen theme with a one-line description. First version had only radius variations (round / soft / square…),
  which looked the same — replaced.
- CSS: `.bs-scope[data-bs]` on #messenger, #ctx and the previews, written to beat the themes' own tails (theme tails are
  switched off unless the style draws one; top / bottom reset so a theme's top tail can't leak into a bottom tail).
- Verified: step 2 opens after picking WhatsApp; previews use the picked theme; choice applied to the chat and kept after
  reload; screenshots of all 8 in the WhatsApp and OddsClub themes.

### 2026-11-25 — loading a room: skeleton bubbles, then a soft fade-in
- Owner: "messages appear out of nowhere, no loading state like a skeleton".
- Before: placeholders only for the very first lounge load, and only once the live connection was up — so the room said
  "Start the conversation" (empty) while loading; groups / private chats / help threads had nothing at all.
- `roomReady(id)` knows when each kind of room has its messages (lounge & match rooms & help chat: first load; a group:
  its list; a private chat: once accepted; a member's help thread for the team: when opened). Until then: 7 placeholder
  bubbles (incoming with avatar, outgoing on the right, one or two lines), built as real rows so they take the theme's
  colours and the chosen bubble style, with a soft shimmer. Then the newest 14 messages fade up one after another
  (`soft-in`) instead of popping in; placeholders no longer count as messages (no "new message" bounce).
- Verified with the live stream held back 3 s: 7 placeholders shown (OddsClub theme; WhatsApp + Comic bubbles), then the
  messages arrived with the fade, no empty-room card in between. Group / private-chat loading uses the same path but
  wasn't slowed down separately.

### 2026-11-25 — group info polish: no link underline, tags on one line, long member lists
- Owner screenshots: the room name in the chat header was underlined on hover (looked like a link); the "Team" tag
  wrapped onto its own line and stretched across the row; "what if there are many members?".
- Header: no underline; a light fade on hover only (still tappable / keyboard-reachable).
- Tags: the "Team" tag used the class `team`, which the match cards style as a full-width flex row → renamed
  `rs-tag-team`. Member rows (`nameLine`) keep the name and its tags on one line: the name shortens with "…", the tags
  never wrap. Same in the admins' room sheet (it also shows "· You" and the Team tag now).
- Many members: group info shows the first 8, a search box ("Search members", filters as you type without losing focus)
  and "Show all N members". The admins' room sheet shows 10 per section, then "Show N more".
- Verified (French, dark WhatsApp theme, team-made group with 15 members): no underline on hover; "Propriétaire" +
  "Équipe" on the name's line; 8 shown + search + "Voir les 15 membres"; "mo" → Jules Moreau, Moussa Traoré; show all → 15.
  Test accounts and room removed.

### 2026-11-25 — chat wallpapers (managed in the back office); welcome page when no conversation is chosen
- Owner: "add wallpapers in conversations — they will be managed in admin, we add them manually"; and "opening the chat
  opens the first conversation directly; there must be a blank page with a description and logo like WhatsApp".
- Wallpapers: new collection `wallpapers` + back office → Wallpapers (`/admin/wallpapers`, nav under Stickers): upload
  photos or patterns (shrunk in the browser first, one per request; server: WebP, photo ≤ 2000 px and ≤ 450 KB, pattern
  ≤ 600 px), live preview behind two sample bubbles, rename, Photo / Pattern switch, Darken slider (mixes in the chat
  theme's background colour so messages stay readable), shown / hidden, order, delete. Sent to the site as
  `cfg.wallpapers`.
- Chat: the theme sheet now has 3 steps — Theme → Bubble style → Wallpaper ("Wallpaper →" from step 2; a "Wallpaper"
  button on step 1; Discord goes straight from the theme to the wallpaper). Choices: Theme default, Plain, then ours,
  each a mini chat preview in the chosen theme and bubble style. Kept per device (`ps_wall`); a deleted wallpaper falls back
  to the theme's. Pictures start loading when the sheet opens.
- Welcome page: opening the chat with no room chosen (wide screens) now shows a welcome page — logo, the chat's title,
  "Pick a room or a conversation on the left…", three highlights, "House rules apply · 18+" — instead of the lounge. Nothing
  counts as viewing the lounge behind it (`viewing()`): no presence in it, no read marking, no unread reset, no highlight
  in the room list. Phones keep showing the room list first.
- Verified (visitor, 1280 px): /chat → welcome page, no room highlighted; sheet → 4 wallpaper cards (Theme default, Plain,
  a test photo, a test pattern) with previews; picking the photo → the conversation shows it (darkened 20 %); opening a room
  hides the welcome page. Test wallpapers removed. The back-office page type-checks but wasn't clicked through (no team
  sign-in available to me).

### 2026-11-25 — messages page by page per conversation; voice messages play one after another
- Owner: "it doesn't fetch all messages at the same time, right? there is pagination and per conversation?" and "no auto
  play for voice messages like WhatsApp".
- Before: on connect the server sent the latest 400 messages of the lounge + all match rooms together (a busy lounge could
  push a match room's history out), 300 of the help chat, 60 per private chat (≤ 40), 80 per group (≤ 30); nothing older
  could ever be reached.
- Now: `PAGE = 40` per conversation — the lounge and each match room get their own latest 40, as do the help chat, every
  private chat, every group, and a member's thread for the team. New `history` action (`/chat-api/history`
  {room, before}) returns the 40 before a time + `more`, with the same rights as live reading (group: canRead; private
  chat: its two members, accepted; help chat: its member / the team) and the same media locks.
- Chat: scrolling near the top of a conversation loads the previous page (dots at the top while loading); what is on
  screen stays put (scroll anchored from the bottom; older rows don't count as "new" and don't animate in); if a page
  doesn't fill the screen the next one loads by itself; at the beginning "This is the start of the conversation". The
  browser keeps up to 3000 messages per list.
- Voice: when a voice message ends and the very next message is a voice message too, it plays next after a short pause
  (scrolled into view; downloads first if needed). Tapping another voice message or stopping cancels the chain.
- Verified (help chat with 90 older texts + 2 voice notes): opened with 40; top → 80, view kept in place; top again → all
  92 and "This is the start of the conversation"; voice 1 played, then voice 2 by itself. Test account and data removed.

### 2026-11-25 — load-test data: thousands of messages in the lounge and the group
- Owner: "insert as many messages as possible in the lounge and in any existing group".
- New script `src/scripts/seed-chat-load.ts` (`pnpm seed:chat-load`, options `--lounge N --group N`, `--remove`):
  creates 24 "seed fan" accounts (seed-fan-NN@oddsclub.test), then writes straight to the database (no live broadcast):
  lounge ≈ 3000 messages over the last 30 days (¼ from the team account, the rest from the seed fans), every active group
  ≈ 1500 written by its own members + its team creator (memberships unchanged; channels: only admins / the team). Bursts
  of back-and-forth and ~12 % replies quoting an earlier message. All tagged (clientId "seed-load-…");
  `pnpm seed:chat-load --remove` deletes the messages and the seed fan accounts.
- Ran it: lounge 3002 messages (3000 + the 2 real ones), "Les Agents" 1504; 548 replies. Stored like real messages
  (ObjectIds, dates; Payload reads authors). Browser: the lounge opens with 40 and each scroll to the top adds 40
  (checked up to 280), replies and names show.

### 2026-11-25 — the member's help chat has an id in its address; refresh stays in it
- Owner: "why doesn't the partner conversation have an id instead of 'support'? and refreshing in it goes to the blank
  page".
- Address: the member's help chat is now /chat/team-<member id> — the conversation's own id (the team opens the same
  conversation as /chat/sup-<member id>). Old /chat/support links still open it and switch to the new address.
  (Internally the room stays 'support'.)
- Refresh: after a refresh the account arrives a moment after the page, so 'support' wasn't a known room yet and the chat
  fell back to the welcome page (private chats and groups already waited; the help chat didn't). Now it waits for it too,
  showing placeholders with the header / box hidden (`want-room`) instead of another room or the welcome page; a visitor
  (no account) gets the welcome page.
- Verified: open → /en/chat/team-<id>; reload → straight back in the help chat with its messages; /en/chat/support → same
  conversation, address switched. Test account removed.

### 2026-11-25 — darken the wallpaper yourself; palette button menu (Theme / Wallpaper)
- Owner: "let them darken the wallpaper they choose, and a quick way to the wallpaper (not through theme etc.), without
  touching the current flow" → then "the same button, with a popover: Wallpaper or Theme".
- Darken: picking one of our wallpapers shows a "Darken" slider (0–80 %) under the list; it starts at the back office's
  value, changes the chat behind the sheet and the chosen card live, and is kept per wallpaper on the device
  (`ps_wall_dim`). Hidden for "Theme default" / "Plain".
- The palette buttons (chat header and room list) open a small menu: "Chat theme" (the usual theme → bubbles → wallpaper
  steps, unchanged) or "Wallpaper" (straight to the wallpaper step). Closes on outside tap, Escape (focus back to the
  button), Tab, resize; ↑ / ↓ move between the two. No extra button in the header.
- Verified: menu items, Wallpaper → step 3, Chat theme → step 1, outside / Escape close, arrows, room-list button menu
  on screen; slider 20 → 60 % applied live and kept after reload. Test wallpaper removed (the team's own uploads kept).

### 2026-11-25 — groups & channels: who sees it, reading before joining, how people join (separate settings)
- Owner: "no setting for whether people who aren't signed in can see a group / channel, or non-members, and whether they
  request to join or join directly".
- Before, one "join" setting decided everything (open = everyone sees & reads; request = everyone sees, nobody reads;
  invite = hidden). Now three separate settings on `chat-rooms`:
  · visibility: Everyone (also visitors) · Signed-in members · Only its members (hidden; invited / requesting people see it)
  · preview: "Can read before joining" (people who see it read it without joining; off → locked card + join / request)
  · join: Join directly · Ask to join (admins accept) · Invite only (by name or the invite link; a visible invite-only
    room now says "…is invite only. Ask one of its admins…" instead of a request button that can't work).
  Older rooms keep their behaviour (empty fields derived from join: `roomVisibility()`).
- Enforced on the server (`rules()` in chat/groups.ts: visible / canRead), in live delivery (hooks: non-members get new
  messages only where they may read), history, receipts. Editable in the back office (room page + new room; list shows
  "Who can see it" and "How people join") and in the chat's room settings (owners / admins). Join wording updated in
  the database where it hadn't been edited.
- Verified with 4 test rooms: visitor sees A (locked) + D (reads), not B (signed-in only) or C (hidden); a signed-in
  non-member also reads B; the owner sees all; "Les Agents" unchanged. Browser: owner's settings show the 3 choices;
  turning on "read before joining" lets a visitor read A at once; D shows the invite-only message; a non-member gets a
  new message in B live. Test rooms and accounts removed.

### 2026-11-25 — sign-in offered when opening the chat signed out (continue as guest)
- Owner: "when the chat opens, the sign-in dialog must show if he isn't signed in, but he can dismiss it and continue as
  a guest".
- Opening the chat (a chat address, or from the site) while not signed in: once the chat knows nobody is signed in, the
  sign-in sheet opens by itself (~0.7 s), with "Sign in to write, react and chat privately. You can also look around as a
  guest." and the way out labelled "Continue as guest" (Escape / backdrop also close it). Shown once per browser session
  (sessionStorage `oc_auth_prompted`), never when signed in, not over another open sheet, not when an invite link is being
  handled (that opens sign-in itself). The usual "Sign in" buttons keep "Not now" and the normal intro.
- Verified: visitor on /en/chat → sheet with "Continue as guest" → closed → reload: not shown again; gate "Sign in"
  button → normal sheet; new visitor via the home page's "Open chat" → shown; signed-in member → never. Test account removed.

### 2026-11-25 — switching conversations animates
- Owner: "messages show up instantly, without motion, when going from one conversation to another".
- On a room change: the message area fades in (`#wallIn.room-in`, .28 s), the newest 14 messages rise in one after
  another (the `soft-in` used after the loading placeholders, 12 ms apart), and the header's picture (scale) and name
  (slide from the right) come in (`hdr-in`). Not on redraws inside the same room; nothing moves with reduced motion.
- Verified (lounge ↔ Les Agents, sampled every 60 ms): area 0 → 1, older rows before the newest, title 8 px → 0, all
  done in ≈ 350 ms.
- Follow-up (owner: "when I go back to the site and open the chat again the dialog doesn't show, as if it persists"):
  it was once per browser session. Now it is offered every time the chat is opened signed out (from the site, a link, a
  reload) — but only once per opening, not on every room change (`UI.prompted`, reset when the chat closes). Verified:
  open → shown; guest + room switch → not shown; close to the site and open again → shown; reload → shown.

### 2026-11-25 — group / channel picture (photo or colours), confirm before upload, tap to see full size
- Owner: "we can't edit or change the profile of a group or channel, even in admin" → "choosing an image must not upload
  right away (a wrong pick wastes space): preview it and confirm" → "tapping a profile should preview it" → "also in the
  admin portal".
- Rooms now have a picture: `chat-rooms.photo` (media, cropped square 512 px) or one of 10 colours (`ROOM_COLORS`,
  `gradient`). Shown in the room list, header, group info, room settings, back-office list and room page; changes reach open
  chats live.
- Chat (owner / admins / the team → room settings): picking a photo shows it as a preview ("Preview — not saved yet",
  dashed frame) with Save photo / Choose another / Cancel — nothing is uploaded until Save (closing the sheet drops it);
  Remove photo; colour swatches (saved at once). Server: `room-photo` (multipart; adminOf) and `room-color`.
- Back office → Groups → a room: "Picture" card with the same preview → Save photo / Choose another / Cancel, Remove photo
  and the colours (`groupPhoto`, `groupColor`).
- Tap / click to see full size: the room's picture in group info and room settings (also an unsaved preview), a person's
  picture on their card (chat); in the back office (`PhotoZoom`): the room page picture, a member's photo on their page,
  the team chat profile photo. Profile pictures are now stored at 512 px (was 256) so they're sharp full size.
- Fixes found while testing: the room photo url needs `filename` in the media `select` (else url is null); Escape now
  closes the full-size viewer before the sheet under it.
- Already fine (checked): a member's own profile photo and the team chat profile photo only upload on Save.
- Verified in the chat: pick → local preview, no upload; Cancel → old picture; Save → exactly 1 upload, the photo (512×512)
  in list + header for the owner and live for a member, group info shows it; tap → full size; Escape closes only the
  viewer; Remove → colours back; a swatch → new colours live for the member. Back office type-checks (no team sign-in
  available to me to click through). Test room and accounts removed.

### 2026-11-25 — message texts encrypted at rest (master key + one key per conversation)
- Owner: "are text messages encrypted?" (no — readable in the database) → "yes do it, explain first" → "with the strong
  key from .env plus a key per conversation" → "go ahead".
- `src/chat/crypto.ts` + `chat-keys` collection (details in ARCHITECTURE "Message encryption"): CHAT_MASTER_KEY locks a
  random key per conversation; texts (messages, reply quotes, report snapshots, request notes) encrypted with AES-256-GCM
  bound to their conversation; Payload field hooks encrypt on save / decrypt on read, so the chat, live delivery, history,
  moderation and back office are unchanged. Room / account deletion erases the conversation key.
- `pnpm chat:crypto` (status, `--encrypt [--dry-run]`, `--decrypt`, `--rotate`); the load-test seed encrypts too.
  A strong key was generated into the local `.env` (git-ignored); `.env.example` documents it.
- Migrated: 5065 existing texts encrypted in ≈ 2 s; 0 plain left; 3 conversation keys (lounge, Les Agents, one
  other conversation).
- Verified: raw database shows only `enc:v2:…` (message, reply quote, report snapshot, request note), the conversation key
  only locked, `/api/chat-keys` → 403; the chat shows normal text (new message + reply quote, after reload; lounge 40 →
  160 messages by paging, 0 unreadable); reporting works and moderators read the text; erasing a conversation key makes its
  texts read "🔒 … can’t be read"; `--decrypt --dry-run` sees all 4514 documents. Test data removed.
- Production: add CHAT_MASTER_KEY (same value as local, or a new one + run `pnpm chat:crypto --encrypt` there) BEFORE
  deploying; keep a backup of the key.

- Follow-up: `docs/ENCRYPTION.md` — operations guide for owners / developers (what is encrypted, keys, `pnpm chat:crypto` commands, encrypting a new environment, decrypting, rotating the master key, shredding, troubleshooting). Linked from HANDOFF and ARCHITECTURE.

### 2026-11-25 — full database snapshot: `pnpm data:export` → `pnpm seed` restores it on a new database
- Owner: "create a full seed of the data we have now so when we move we just run seed" — everything, database only (files
  stay on R2, same bucket).
- `src/seed/snapshot.ts`: `pnpm data:export` writes every collection (MongoDB Extended JSON, one document per line, so ids,
  dates and relations come back exactly) + `manifest.json` (date, counts, master-key fingerprint) into `seed-data/snapshot/`
  (previous kept as `snapshot-previous`; `/seed-data/` git-ignored: e-mails, password hashes, private messages). Skips
  `payload-locked-documents`, `payload-kvs`.
- `pnpm seed` (and the automatic seed on start): empty database + snapshot present → restore it, then add any newer texts;
  otherwise unchanged. `pnpm seed --restore --yes` replaces a non-empty database. Restoring stops before writing if the
  server's CHAT_MASTER_KEY differs from the snapshot's (encrypted texts would be unreadable).
- Guide: `docs/MOVING-DATA.md` (linked from HANDOFF commands; `OC_SNAPSHOT_DIR` in .env.example).
- Verified: export 5254 documents / 24 collections in ≈ 2 s (2.3 MB); `pnpm seed` into a new empty database restored all
  of them (every count equal), messages decrypt with authors, partners keep their hero images, group and site settings
  there, team account same id + password hash; a second `pnpm seed` doesn't restore again; `--restore` without `--yes`
  refuses; another master key → stops with a clear message. Test databases dropped; the real database untouched.

### 2026-11-26 — deployment guide + a working Dockerfile
- Owner: "I'm going to deploy it, write an md file for deployment".
- `docs/DEPLOYMENT.md`: why it must be ONE long-running server (the chat's live connections and presence live in memory —
  not Vercel / serverless, no auto-scaling), requirements, every environment variable, three ways to run it (VPS with pm2 +
  Nginx/HTTPS incl. the live-chat proxy settings, Docker, a platform such as Railway / Render / Fly / DigitalOcean), the
  database (restore the snapshot or start fresh → first account at /admin), post-deploy checklist, updating, backups,
  troubleshooting. Linked from HANDOFF.
- `Dockerfile` replaced (the template expected `output: 'standalone'` and a `public/` folder this project doesn't have):
  pnpm install → build with placeholder env → `pnpm start`, full app kept so `pnpm seed` / `chat:crypto` /
  `data:export` work in the container; `.dockerignore` added (no `.env`, `seed-data/`, `node_modules`, `.git`).
  The template was kept in the scratchpad only.
- Verified on a copy of the project (the running dev setup untouched): `pnpm build` succeeds (≈ 20 s), also with only
  placeholder env and no reachable database (what the Dockerfile does); `pnpm start` serves /en, /fr, /en/chat,
  /admin/login, robots, sitemap (200, ≈ 40 ms) and the live chat stream delivers decrypted messages. Not verified: the
  Docker image build itself (Docker's engine wasn't running).
- Noted: `src/app/my-route/` (template example route) still answers at /my-route — optional to delete.

### 2026-11-26 — Atlas: data went into `test`
- Owner: "why does it add the seed in `test` on MongoDB?" — the Atlas `DATABASE_URL` had no database name, so MongoDB used
  `test`. `test` held only the default demo content (1 account, 14 partners — added more than once — 641 texts, no members or
  messages): the server's automatic seed had filled it before the snapshot could be restored.
- Fixed the local `.env` (password untouched): `…mongodb.net/oddsclub?retryWrites=true&w=majority`. Ran `pnpm seed` → restored
  the snapshot of 2026-11-26 11:08 into Atlas `oddsclub`: 5254 documents / 24 collections (≈ 25 s); checked: 26 members,
  5 partners, 646 texts, 4521 messages (decrypt fine), 3 conversation keys, 18 media, 3 wallpapers.
- Left for the owner: delete the `test` database in Atlas (not touched). Atlas steps + this case added to DEPLOYMENT.md /
  MOVING-DATA.md troubleshooting.
- Follow-up: `test` is the database of ANOTHER site (not to be deleted). Inspected read-only: its data dates from Nov 17–24;
  OddsClub had added today 4 partners (1xBet, 888STARZ, Melbet, Betwinner — the other site's partners use other fields), and
  created translations (641) / languages (2) / globals (2) / member-roles (1) + 20 empty collections. No blocking index on
  the shared `partners` (only date indexes); `users` has the usual unique e-mail. With the owner's OK: backed up everything
  removed to `seed-data/test-cleanup-backup.json` (git-ignored), then removed only those (checks: exactly 4 partners by slug
  + date; whole collections only if every document was from today; empty collections only if still empty). `test` now:
  only the other site's collections, counts unchanged (partners 10, users 1, …). The owner's `pnpm seed` output
  ("0 created") was correct: `oddsclub` was already restored.
- Follow-up: `pnpm seed` now says why it skips the snapshot ("the database \"oddsclub\" already has data, so the snapshot was not restored (nothing to do). To replace its data with the snapshot: pnpm seed --restore --yes") instead of only "translations: 0 created" — the owner thought the restore had failed.

### 2026-11-26 — partner switch: the page glides to the new text lengths instead of jumping
- Owner screenshot (hero CTA + promo box): "not animated when text changes length or a card disappears — the site jumps".
- `setBrand`: GSAP **Flip** (bundled with gsap, now registered) records the blocks around the partner's texts
  (`BRAND_FLIP`: hero intro / CTA row / promo box, join steps, join buttons incl. the terms link that shows or hides, code
  card) before `applySite()`, then animates them from their old size / place to the new one (.6 s, power3.inOut, sizes
  animated without scaling so text isn't stretched); something that appears fades / scales in. The texts keep their own
  crossfade. `.is-flipping` turns the blocks' CSS transitions off while they move (the promo box has a hover transition).
  No animation on first load or with reduced motion.
- Type-checks. NOT checked in a browser: no dev server was running and starting a test server was declined.

### 2026-11-26 — favicon: visible on every tab, optional dedicated icon, refreshed when changed
- Owner: "the logo isn't applied as favicon in the back office / search engines — I see nothing".
- Cause: the icon WAS made from the logo, but the logo is a wide silver-white "ODDS" wordmark in the middle of a big
  transparent 512 px square: at 16–48 px only ~7 % of the icon had any pixels, pale on transparent → invisible on light tabs.
- `brandIcon` (src/lib/brand-images.ts): margins trimmed; the logo is centred on a rounded tile in the site's dark colour
  (default partner `night`), so a light logo shows on light and dark tabs (Apple 180 px: square, iOS rounds it).
- New optional Site settings → **Browser tab icon** (`site-settings.icon`, trimmed 512 px PNG): when set it's used as it
  is for the tab / home screen / search results instead of the logo tile (a wordmark can't be read at 16 px).
- Icon links carry `?v=<icon or logo id>-<colour>` (site page metadata + back-office layout, now generateMetadata) so
  browsers and crawlers fetch the new icon when it changes; `/favicon.ico` unchanged path (48 px).
- Site settings previews now show the real generated icon on a light and a dark tab and in the search result.
- Verified: rendered 16 / 32 / 180 px from the real logo on light and dark backgrounds — visible navy tile with the logo.
  Type-checks. Back office not clicked through (no running server / team sign-in available to me).
- Follow-up (owner: "check what you did on the hero yourself"): tested on the running site — the FLIP version was wrong:
  in the centred button row, giving the promo box its old width during the animation re-centred the row, so the Claim
  button was off by half the width change (21 px / 89 px) and overshot, briefly sliding under the promo box. Replaced
  FLIP (plugin no longer used): `brandSizes()` animates only the SIZE of the blocks holding the texts (promo box, hero
  intro, steps, code card code / bonus) from old to new — the browser lays out the neighbours on every frame, so they glide
  along; the terms link opens / closes (width + fade) instead of popping. Verified at 1600 px over 4 switches
  (Betwinner ↔ 1xBet, Betwinner ↔ New partner, sampled every 55 ms): promo width and Claim position change smoothly in one
  direction, gap between them constantly 12 px, no jump at the end; mid-frame screenshot clean; 390 px: stacked, no movement.
- Follow-up (owner screenshot, French hero sentence: "these texts too"): only the partner's name faded; the rest of the
  sentence re-wrapped instantly (words jumping between lines). Now the whole sentence crossfades: a copy of the old one
  (`.brand-ghost`, same parent, exact position / width) fades out while the new one fades in — an even crossfade (the
  two add up to one visible sentence every frame), with the block's height gliding as before. Applies to the hero intro and
  the join steps (`BRAND_TEXTS`). Verified (FR, 430 px and 1600 px): ghost exactly on the old paragraph, old + new = 1.00
  in every frame, steps crossfade too, no copies left — also after 4 switches 90 ms apart (final text right, opacity 1).

### 2026-11-26 — features section (3D phone): menu links, back to top and fast scrolling look deliberate
- Owner screenshot of "Your edge on every match": "looks like a beginner: scroll quickly, click the menu (Bonus), or the
  back-to-top button at the bottom — see what happens in that section".
- Reproduced on the running site (1440 px): during back-to-top / menu jumps the phone was frozen in its pose at the start
  (from the bottom: back-facing, tilted) floating over every section flying past, then blended slowly into place; the
  callouts played their entrance for every feature passed (half-drawn callouts mid-flight).
- Now (`JUMP`, `__phoneJump`, frame loop): a jump fades the phone (.22 s) and the callouts (`.features.jumping`) out for the
  flight; the phone follows the destination pose / screen unseen (screen shown directly, no turn); on arrival it fades and
  scales back in (.6 s) and only the arrival feature plays its entrance once. Wheel / touch / key during a jump ends it.
  Removed the old frozen "held" pose. Verified: back to top → phone 0 during the flight, 1.0 at the top with the partner's
  home screen; Bonus link → arrives on the welcome-bonus screen; callouts hidden in flight.
- Fast wheel flicks: the steady-rhythm chase owed up to ~1.7 s of turning after the page had already left the section (the
  phone keeps showing in the sections below). Owed turns now finish fast once outside the features (boost 4 per turn owed);
  inside them the catch-up is a bit quicker (0.6 instead of 0.35). Measured: flick past the whole section → phone settles
  0.3 s after the page (was ≈ 1.7 s); flick stopping inside → 1.2 s of calm turns.
- The cut-off left texts in the screenshot: no width between 880 and 1440 px cuts a callout (checked) — the screenshot crop.
- Follow-up (owner: "you made the mockup disappear on back to top / Bonus / Odds — let it travel there as before, just
  without spinning until it arrives"): the phone no longer fades out. During a jump it stays visible and follows the page's
  position and size, but its rotation is fixed to an upright pose facing you (the nearest front-facing angle; settles into it
  over ½ s from wherever it was) — the scroll-driven pose itself turns as the page flies, so it isn't used during the jump.
  On arrival it glides (shortest way, .9 s) into the live pose; if the destination shows another screen it then turns once
  and swaps at the half turn (as before). Callouts still step aside for the flight. `window.__phonePose()` (read-only) added
  for checks. Measured (rotation as seen on screen): back to top — 0° while flying, 31° landing glide; Odds — 0° in flight,
  6° landing; Bonus — 0° in flight, one turn on arrival to show the welcome-bonus screen; phone visible throughout
  (opacity only lowered by the usual footer fade).

## 2026-11-26 — Link previews & favicon on the live site (Render)

- Problem on Render: `NEXT_PUBLIC_SERVER_URL` was not set, so the preview image pointed at `http://localhost:3000`; the
  `/brand/*` and `/favicon.ico` routes answered 500 (the logo was fetched through the public address from inside the
  container); chat pages had no preview tags at all (WhatsApp showed a bare "Community · OddsClub").
- `src/lib/brand-images.ts`: the logo is read through the server's own loopback first (then `NEXT_PUBLIC_SERVER_URL`, then
  the request address), with an 8 s timeout; if it still fails the icons fall back to the default mark (never a 500) and
  the reason is logged as `[brand] …`. The share image now shows the trimmed logo large and centred.
- `src/lib/brand.ts` `publicOrigin()`: `NEXT_PUBLIC_SERVER_URL`, else the address the request came in on
  (`x-forwarded-host` / `x-forwarded-proto`), so previews are absolute and correct even before the variable is set.
- New `src/lib/site-metadata.ts` `siteMetadata()`: one place for Open Graph / X card / icons / theme colour; the preview
  image URL is versioned (`/brand/og?v=…`) so a new logo gives a new preview. Used by the home page and the chat page.
- Chat page: every chat link gets the logo card. A **public** group's link (`/chat/g-<id>`) shows that group's name,
  description and picture; an invite link (`/chat/join-<token>`) shows the group it invites to. Hidden / members-only
  groups only get the generic community card. Group pictures are served as JPEG by the new `/brand/room/<id>` (public
  groups, or with the invite token) since WhatsApp doesn't reliably show .webp.
- Checked locally: `/en`, `/en/chat`, `/en/chat/g-…` have absolute og:image / twitter:image / icons; `/brand/og`,
  `/brand/icon/32|192`, `/favicon.ico`, `/brand/room/<id>` → 200; unknown room → 404. Type-check clean.
- `docs/DEPLOYMENT.md`: troubleshooting row for missing link-preview logos.

## 2026-11-26 — Links to a conversation that isn't yours

- Opening `/chat/pm-<id>`, `/chat/sup-<id>` or `/chat/g-<id>` for a conversation the viewer has no access to (someone
  else's private chat, a hidden group, a deleted room) waited for it forever: the address kept the foreign id, the
  "waiting for the room" state stayed on, and the Community lounge showed behind it. The server was already safe
  (`history` / hello only send a private chat to its two people and a group to those allowed to read it).
- `engine.ts` `giveUpWantRoom()`: called when the groups arrive (the last part of each connection's data); if the room
  still isn't in the viewer's list → stop waiting, back to the room list (`/chat`) with "This conversation isn't
  available to you." (new string `chat.roomUnavailable`, en + fr). Checked: foreign pm link → room list + note; unknown
  group → same; a real public group link still opens after a refresh.
- Found while testing: the local database's logo file (`brand-logo-1795546324466.png`) is gone from R2. The local and
  Render databases share one R2 bucket; replacing the logo on Render removed the old logo's file, which the local copy
  still points at. Re-upload the logo locally, and use a separate bucket (or prefix) for local work.

## 2026-11-26 — Phone long-press menu closing at once; wallpaper behind the input

- Long-press on a message (phones) opened the menu and closed it straight away. Causes: (1) when the finger was held a bit
  longer than ~0.45 s, the tap the browser makes from the lift landed on the menu's backdrop (`ctxBg`) and closed it;
  (2) any window resize closed it — on phones the height changes all the time (keyboard closing, address bar sliding);
  (3) the message text was selectable, so the phone's own selection + Copy bar fought with our menu.
- `engine.ts`: the press that opened the menu by holding is remembered (`held`); its lift sets `CTX.liftAt` and the
  `touchend` is cancelled (no tap made from it); the backdrop ignores taps within 400 ms of that lift. The menu now closes
  on resize only when the width changes (rotation). `site.css`: no text selection on bubbles on touch screens (`hover:none`
  + `pointer:coarse`) — Copy is in our menu.
- Wallpaper: the bar under the message field (`.dock`) kept the theme's solid colour; with a wallpaper chosen
  (`data-wp` cover / tile) it is now see-through, so the wallpaper runs to the bottom like WhatsApp. Theme backgrounds
  unchanged.
- Checked on an emulated phone (390×780, real touch events): hold 0.5 s and 1.2 s → menu stays open, no text selected;
  a tap on the backdrop still closes it; with a tile wallpaper the dock is transparent (screenshot).
- Follow-up from the owner's screen recording (Android Chrome, on Render = old code): the menu opened, then closed
  ~0.25 s later **with the finger still down**. Cause: our menu opens at 0.42 s; Android's own long-press (`contextmenu`,
  ≈0.5–0.65 s) then arrives on what is under the finger now — the menu's backdrop — whose handler closed the menu; Android
  also sends `pointercancel` then, which the first fix took for the finger lifting. Now: `contextmenu` anywhere on the
  menu is swallowed and only closes it from the backdrop more than 1.5 s after it opened; `pointercancel` no longer
  counts as a lift. Replayed the Android sequence on the emulated phone (hold → contextmenu on `ctx-bg` + pointercancel →
  lift + stray click): stays open; a later tap on the backdrop closes it.
- Slip while editing: an inline `//` comment inside a one-line function swallowed its end → the page 500'd for a minute
  (`Expected '}'`), fixed with `/* */`. Note: tsc doesn't check `engine.ts`, so it didn't catch it — load the page after
  editing that file.
- Lifted copy re-wrapping: `openCtx` measured the message while it was still shrinking back from the press
  (`.bubble.pressing` = scale .96), so the copy was made ~4% narrower, its text re-wrapped (the time dropped to a new line)
  and it jumped in height during the lift animation (visible in the owner's video). Now the message is measured with its
  transform switched off for that instant, and the copy gets that exact width and height (border-box). Checked on a
  360 px emulated phone, 6 messages: copy width/height = original, no overflow, same text height.

## 2026-11-26 — Phone keyboard & message box, picture picker, bubble-style cards (owner's Android screenshots)

- Keyboard covering the message box: the chat is `position:fixed; inset:0`, and phones open the keyboard *over* the page
  (Android Chrome's default, iOS Safari), so the box sat half behind the keys with no gap. `engine.ts`: the open chat is
  sized to the visible area (`visualViewport` → `--vvh` / `--vvt` on `#messenger`, `kb-open` when the keyboard is up);
  a conversation read to the end stays at the end; pinch-zoom is left alone. `site.css`: `.messenger.open` uses those
  values; `kb-open` gives the dock 14 px of space above the keys.
- Send keeps the keyboard open: tapping the send button no longer takes the focus from the text box
  (`pointerdown`/`mousedown` default prevented while the box has focus; the tap still sends).
- Picture editor: closing it (✕) or sending from it now puts the keyboard away (it used to focus the message box again).
- "Can't be used as a photo" on the first pick, fine on the second: Android's picker hands over a file it may still be
  copying. The picked file is now read fully first (up to 4 tries, 350 ms apart), its type is taken from its first bytes
  when the phone gives none (JPEG/PNG/GIF/WebP/HEIC/AVIF), and the editor opens from the bytes in memory. If it still
  can't be read: "That picture couldn't be opened…" (`chat.err.picRead`, en + fr).
- Bubble-style sheet: the step title (with ←) stays pinned while the cards scroll (it was cut by the sheet's edge); on
  narrow phones the mini chats are drawn smaller (`zoom` .8 ≤420 px, .7 ≤380 px) so the bubbles fit whole instead of
  running out of the card.
- Checked on emulated phones: chat height = visible height (760 → 420 px: dock bottom at 420); send button keeps the
  focus in the box; a PNG without extension/type opens the editor with no error; ✕ leaves nothing focused; bubble cards
  at 340/360/375/412 px: nothing runs out of the card. The real keyboard can't be emulated — to confirm on the phone.

## 2026-11-26 — Checked on the iPhone simulator (iPhone 16e, iOS 26.1, Safari)

- Driven with `safaridriver` (Safari in the simulator, `safari:useSimulator`) + `xcrun simctl io booted screenshot`.
  Limits: in automation mode Safari never shows the on-screen keyboard, and real taps on the simulator need it in front
  (no screen-recording permission to aim them) — so typing with the real keyboard still has to be tried by hand.
- Found: the sign-in form that opens with the chat focused the e-mail box by itself → on iPhone the keyboard popped up
  uninvited and covered the password field and the buttons. `chatBackend.ts` `focusFirst()`: on touch screens a text
  box is no longer focused automatically (the form itself takes the focus, no ring); computers unchanged. Checked on the
  simulator: sign-in opens with the whole form visible, no keyboard.
- Pop-up forms follow the keyboard like the chat: the visible-area values (`--vvh` / `--vvt`, `kb-open`) now live on the
  page root; `.sheet-wrap.open` uses them and its sheet's max height fits above the keyboard.
- Bubble-style cards on iOS Safari: all bubbles whole (screenshot).

## 2026-11-26 — Several photos at once (like WhatsApp)

- Picker (`#picFile`) takes several pictures (up to 10; more → "You can send up to 10 photos at once."). Each one is read
  fully first (Android fix above), checked (type, 10 MB), then all open in the picture editor.
- Editor (`engine.ts`): a strip of thumbnails above the caption (tap = switch; dashed "+" = add more, up to 10) and a
  trash button in the toolbar (only with 2+ photos) to drop the current one. Every photo keeps its own crop / rotation /
  flip / drawing / stickers / undo history and caption (`PE.items`, `peSave` / `peLoad` / `peShow`). The text already in
  the message box becomes the first photo's caption. On phones the caption is no longer focused on open (no keyboard
  over the photo).
- Send: one photo → as before (through the message box: rules, slow mode, reply). Several → `sendAlbum`: checks once
  (rules accepted, slow mode, each caption), all appear at once in order, then upload one after the other so they arrive
  in that order; the reply goes with the first; ✕ on one still waiting skips it.
- Slow mode: photos sent together carry a batch id (`batch`); the server (`sendImage` / `prepareSend`) lets the 2nd–10th
  photo of the same batch, same room, within 3 min, through without the wait (`hub.batches`). The first photo still
  waits like any message.
- Safety: `sendImage` in `chatBackend.ts` now passes `pmTo` like voice messages do — without it, a picture from a
  private chat would have been routed as a lounge message (not reachable today: the picture button is hidden in private
  chats, but no longer possible at all).
- New strings (en + fr): `pe.photos`, `pe.photoN`, `pe.addMore`, `pe.removePhoto`, `pe.err.max`.
- Checked on an emulated phone: 3 pictures open with a strip; caption on photo 1 and rotation on photo 2 are kept when
  switching back and forth; trash removes the current one; "+" adds; going past 10 stops at 10 with the message.
  Not checked here: the actual upload of an album (needs a signed-in account allowed to send pictures).
- Follow-up: the picture editor (`.pe`, full screen) now follows the visible area like the chat (`.pe.open` uses
  `--vvh` / `--vvt`): the caption and the photo strip stay just above the keyboard (12 px gap); its height — and the chat's
  — eases with the keyboard (.26 s) instead of jumping; a ResizeObserver on the stage re-fits the photo as it changes.
  Switching photos slides + fades the next one in from its side (240 ms); added thumbnails pop in one after the other;
  removing a photo slides the next one in. Reduced-motion: none of it. Checked (emulated phone, 780 → 430 px visible):
  editor 780 → 515 (mid-way) → 430, caption bottom = visible bottom, photo inside the stage, slide animation runs.

## 2026-11-26 — Chat full screen on phones (no address bar)

- Android browsers: the chat asks for full screen (`requestFullscreen({navigationUI:'hide'})`, `engine.ts` `fsEnter`)
  when it opens from a tap; opened from a link (no tap yet → refused), the first tap anywhere while it is open does it
  (listener on the document, since the sign-in form isn't inside the chat panel). Leaving the chat exits full screen
  (`fsLeave`, only if we entered it). If the person leaves it themselves (Back), it isn't asked again until the next
  opening. Touch screens only; not in an installed app (already full screen).
- iPhone Safari can't hide its address bar from a page. New `src/app/manifest.ts` (`/manifest.webmanifest`: site name,
  navy colours, 192/512 icons from the back office, `display: standalone`) + `appleWebApp` in `siteMetadata` (manifest
  link, `mobile-web-app-capable`, title, black status bar): "Add to Home Screen" opens the site like an app, no address
  bar — also on Android ("Install app").
- Checked: manifest served, tags on the pages, icon 512 → 200. Full screen: the test browser refuses every full-screen
  request (even a bare page), so the calls were checked with a stand-in that behaves like a phone (granted only on a
  tap): home → no request; chat opened by a tap → full screen; leaving → exit; opened from a link → refused, first tap →
  full screen; left by the person → not asked again.

## 2026-11-26 — Buttons show a spinner while waiting for the server

- Chat buttons that ask the server something (sign in, create account, reset password, save profile, join / leave /
  request a group, create / save a room, invite links, report, block, accept / decline…) only faded while waiting and
  looked stuck. `chatBackend.ts`: every `post()` now puts the button the person just pressed (click, or the form's submit
  button, within 2 s) into a busy state until the answer: disabled + `aria-busy`, and after 120 ms (no flash on quick
  answers) `.is-busy` — same size and colour, label hidden, spinner in the button's own text colour. Background requests
  (presence, receipts, lists, history…) and sending messages / reactions never take a button.
- Panels that redraw while working: room settings' Save/Create shows the spinner instead of "…"; group info keeps the
  spinner on the action pressed (others just wait disabled).
- `site.css`: `.is-busy` (+ `busy-spin`), and no fading for a waiting button (`[aria-busy="true"]:disabled`).
- Checked (emulated phone, server answer slowed to 1.6 s): Sign in → spinner, full colour, same width (340 px); after
  the answer the label is back with "Email or password is incorrect."

## 2026-11-26 — Show / hide password (eye)

- Chat sign-in / sign-up / new-password field (`Site.tsx` `#authPassword` in `.pw-wrap` + `#authPwEye`): an eye button
  inside the field toggles show / hide ("Show password" / "Hide password", en + fr, `aria-pressed`). The tap keeps the
  focus and the keyboard in the field; the password is hidden again when the form is sent or closed.
- Back office: new `src/backoffice/components/ui/password-input.tsx` (`PasswordInput`, same props as `Input`, works
  with react-hook-form) — used on the login page, the forgot-password page and both fields of My account.
- Checked: chat (emulated phone) — typed, eye → visible with focus kept, eye → hidden, closing the form → hidden;
  back-office login — eye shows the password. Screenshots look right in both.
- Owner's choice: text on the chat's green (OddsClub chat theme) is now the site navy #0D2747 instead of near-black
  #0B1F05 — green buttons' labels and their spinner, the green send button's arrow and the unread badge
  (`--c-accent-ink`, `--c-send-ink`, `--c-unread-ink`). Contrast on #7CC242: 6.9:1 (readable; white would be 2.2:1).
  The main website's green buttons (`--green-ink`) are unchanged. Checked: label and spinner both rgb(13,39,71).

## 2026-11-26 — Owner's Android screenshot: full screen removed, keyboard gap fixed

- Full screen (previous entry) is **removed**, owner's choice: the browser's full screen also hid the phone's
  notification bar, and a page can't hide only the address bar. The chat stays in the normal browser view; installed
  from the browser ("Install app" / "Add to Home Screen", manifest kept) the site opens with the notification bar and no
  address bar. (The empty strip above the chat header in the screenshot came from full screen + the notch padding; gone
  with it.)
- No space between the message box and the keyboard: in that mode Android shrank the whole page with the keyboard, so
  "page height − visible height" never showed it. Now: the visible area is compared with the tallest seen at this width,
  while a text box has the focus (re-measured on rotation / full-screen change, re-checked on focus in / out).
  Checked (emulated, page shrinking 780 → 430 with the box focused): `kb-open` on, 14 px under the box; closed → 8 px.
- Keyboard suggestions: tried turning autofill off on non-login text boxes — reverted at the owner's request; text boxes
  are as they were.

## 2026-11-26 — Notifications of new messages (Web Push) — built, waiting for the `web-push` package to test

- Owner's choices: private chats, help chat and replies always; joined groups on with a mute per group; lounge and
  match rooms off; lock screen shows sender + text by default (each person can hide the text); team accounts are
  notified of members' help-chat messages.
- Server: `push-subscriptions` collection (device endpoint + keys, account, language; server-only); `pushPreview` /
  `pushMuted` hidden fields on `members` and `users`; `src/chat/push.ts` (`pushForMessage` after every saved message:
  recipients by room type, skips whoever is looking at that conversation, per-device language, removes dead devices on
  404/410); API `push-subscribe` / `push-unsubscribe` / `push-prefs`. `web-push` is loaded on first use (createRequire),
  so a missing package only turns notifications off — it broke the chat pages for a minute while it was a top-level
  import (fixed). Page settings `cfg.chat.pushKey` = the public key only when keys + package are there.
- `public/sw.js` (new `public/` folder): shows the notification (one per conversation, replaced by newer ones), skips it
  if that conversation is on screen, tap → focuses the open tab and opens the conversation (message `oc-open` →
  engine routes it) or opens a new window.
- Chat (`chatBackend.ts`, "Web Push" section): card in the room list ("Get notified of new messages", Turn on / Not now
  for 14 days; on iPhone outside the Home Screen: how to add it), switch + "Show the message text" in the account panel,
  "Mute / Unmute notifications" in group info, subscription re-attached to the signed-in account on connect, turned off
  on sign-out. `engine.ts`: a hidden tab reports no room (so it gets notifications). Strings en + fr (`push.*`).
- Local `.env`: a VAPID key pair was generated (private key not printed). Docs: new `docs/NOTIFICATIONS.md`,
  `docs/DEPLOYMENT.md` env table (`VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`, `VAPID_SUBJECT`).
- Not tested yet: `web-push` is still not installed in this project (`pnpm add web-push` + `pnpm add -D @types/web-push`).
  Type-check clean; chat pages and API answer normally without it.

## 2026-11-26 — Search results: stretched profile pictures

- Owner's screenshot: people found by the room search showed their picture as a long oval. `.ppl-row-item span{flex:1}`
  (meant for the name) also matched the picture (`span.ppl-av`). Now only the name grows; the picture is `flex:none`.
  Checked: a result row's picture measures 36×36. Proposals for a more polished search sent to the owner (not built yet).

## 2026-11-26 — Search mode in the room list (like WhatsApp / Telegram)

- `Site.tsx`: the search box is in a `.search-row` with a clear ✕ (`#searchClear`) and a Cancel button
  (`#searchCancel`, slides in); `#srchHint`, a "Chats" heading (`#srchChats`) and an empty state (`#srchEmpty`).
- `engine.ts` "Search mode": tapping the box adds `.searching` to the side panel — the tabs, notification card, rules
  link, chat requests and online strip make way (on phones the panel header too); one scrolling list with the search
  bar pinned on top: hint before typing → Chats (all rooms whose name matches, whatever tab was chosen, letters
  highlighted with `mark.hl`) → People. Nothing found → icon + "No results for “…”" + a tip. Cancel / Escape / the
  phone's Back leave it (one history step, depth counted); the keyboard's search key and starting to scroll put the
  keyboard away, results stay. A room opened from the results replaces the search step in the history (Back = room
  list in one step).
- `chatBackend.ts`: People results use the same highlight, show two shimmer rows while looking, hide people already
  in an accepted private chat (they're under Chats), and no longer show their own "no results" (the engine's empty
  state covers both). `peopleSearch()` / `searchUpdated` link the two.
- Strings en + fr (`search.*`). Checked on an emulated phone (guest): enter, hint, "ag" → Chats with "Les **Ag**ents",
  nonsense → empty state, ✕ clears, search key closes the keyboard and keeps results, Back and Cancel leave, open from
  results → Back once → list → close → site. People results need a signed-in account: not checked here.

## 2026-11-26 — Notifications tested end to end (web-push installed)

- `web-push` 4 + `@types/web-push` installed by the owner; type-check clean; the page now offers notifications
  (`cfg.chat.pushKey` set).
- Real test (local, Chrome with a normal profile — Chrome has no push in incognito windows, so Playwright's extra
  contexts can't subscribe): test account Amara A. signed in, account panel → switch on → subscribed with Google's push
  service (fcm.googleapis.com), panel "on" + "Show the message text". Bastien H. (2nd test account) wrote in the group
  "Les Agents" while Amara was on the room list:
  - notification shown by the service worker: "Les Agents" / "Bastien H.: Push test: who is watching the match
    tonight?", tag `g:<id>`, opens `/en/chat/g-<id>`;
  - "Show the message text" off → same notification, body "New message";
  - group muted → no notification.
  Cleaned up: the 3 test messages deleted, both accounts left the group, Amara's subscription removed and signed out.
- Fixed while testing: a failed subscription showed Chrome's raw English error; now our message (`push.err.failed`,
  mentions private windows).
- The two load-test accounts `seed-fan-01` / `seed-fan-02@oddsclub.test` (local test data) now have a known test
  password (they had random ones).
- Not tested here: tapping the notification (needs a person), private-chat / help-chat / reply notifications (same
  sending path, recipients chosen in `src/chat/push.ts`), iPhone.

## 2026-11-27 — iPhone (iOS 26 Safari): empty bands + the see-through keyboard

- Owner's iPhone screenshots: an empty band above the chat header and above the home page's top bar, one under the
  message box, and the website showing through the (see-through) keyboard below the chat.
- Bands: the viewport asked for `viewport-fit=cover`, so Safari reported the status bar / home bar as safe areas
  (~59 / 34 pt) although its own bars already sit there → our `env(safe-area-inset-*)` paddings left empty strips.
  Removed from `src/app/(frontend)/layout.tsx` (the paddings now resolve to 0 in the browser).
- Keyboard: the chat was shrunk to the area above the keyboard, so the page behind showed through iOS's see-through
  keyboard. Now (`engine.ts` keyboard block, `site.css`): the chat / photo editor / pop-up forms keep the full screen
  height (`--vvfull`, learnt while the keyboard is down), and only the bottom part is lifted by the keyboard's height
  (`--kb`): the message box (`.dock` margin, + 14 px), the room list's bottom, the editor's caption, a form's buttons.
  Eased (.26 s). The conversation keeps showing the latest message just above the box while it moves (a ResizeObserver
  on the message list keeps it at the end when it was at the end).
- Not checked yet: the owner's dev server was stopped when the change was made (not restarted by me, as agreed).

## 2026-11-27 — Dragging the hero phone on some phones

- Owner: some phones can drag-rotate the mockup, others can't. Not a motion problem: the drag zone (`#dragZone`) is
  meant to have `touch-action: pan-y`, but GSAP's Draggable writes `touch-action: manipulation` inline, which lets the
  browser claim sideways swipes. Browsers that do (Chrome on Android among them) send `pointercancel` after ~28 px →
  Draggable treats it as a release → under the 70 px threshold → the phone springs back. Others never cancel, so it
  worked there.
- Fix (`site.css`): `touch-action: pan-y !important` on `.drag-zone`. No change to any motion / animation / thresholds.
- Checked (emulated phone, real touch events): sideways left / right, a diagonal-start thumb swipe and a slightly
  downward one all switch the partner; a 50 px swipe springs back; a vertical swipe still scrolls the page. It is the
  only Draggable on the site.

## 2026-11-27 — Private chats: pictures / voice setting · notification card loading + "Not now"

- Private chats between members had no setting: pictures were always refused and voice messages always allowed (hard
  wired). New in back office → Chat settings → **Private chats**: "Pictures" (off by default = as before) and "Voice
  messages" (on by default = as before). Stored in `chat-settings.privateChats` {pictures, voice}; applied by the server
  (`sendImage` / `sendVoice` → `chatConfig().pmPictures / pmVoice`, messages `chat.err.pmPicturesOff` /
  `chat.err.pmVoiceOff`) and by the chat (`cfg.chat.pmPictures / pmVoice` → picture button / microphone shown or hidden
  in private chats). The chat with the team always allows both; shared rooms still follow the role's right.
- Notification card: "Turn on" shows a spinner from the tap until done (also while the browser's "Allow
  notifications?" question is open), "Not now" disabled meanwhile; success or a refusal → the card folds away. "Not
  now" folds the card away (height / padding / opacity, .3 s) and is also remembered for the visit in memory — when the
  browser can't store it (private browsing) the card used to come back at the next refresh. The account panel's switch
  pulses while working.
- Upload errors: a failed voice upload said "can't be used as a photo"; now "That recording can't be used".
- Checked: private chat between the two test accounts — picture refused with the new message, voice passes the rule
  (then closed the chat again); card — spinner while the question is open, Not-now disabled, clear message after;
  Not now with storage blocked folds 130 → 26 → 0 px and stays hidden after a refresh.

## 2026-11-27 — Chat text font (theme picker step 4)

- New step "Text font" in the theme sheet (`Site.tsx` `#tsFonts`), reachable from the Theme step ("Font" button) and
  from the palette menu (Theme / Wallpaper / **Font**). 13 choices (`engine.ts` `FONTS`): Theme default (as before),
  This device's font, Inter, Roboto, Open Sans, Lato, Poppins, Nunito, Montserrat, Source Sans 3, Lexend, Atkinson
  Hyperlegible, Merriweather. Each card: "Aa" + name + a sample message in that font + a short description (en + fr).
- Loading: Google Fonts only when chosen (`loadFont`); the cards' previews load only the letters they show (`&text=`).
  Saved per device (`ps_font`), applied at start.
- Applied everywhere in the chat: `--font-chat`, `--font-title` and `--body` set on every themed part (messenger, menus,
  every chat sheet, the palette menu, the photo viewer, toasts; the photo editor lives inside the messenger). On the
  OddsClub theme (tall display titles) the titles get weight 800 with a text font. Theme previews keep their own font.
- Checked (emulated phone): with Poppins — bubbles, room list, header, search, message box, sheet title + buttons,
  sign-in button, toast, chat title all Poppins; kept after a reload and after changing theme; "Theme default" brings
  back the theme's own font.
- Follow-up (owner): fonts in a 2-column grid like the other steps, and clearly different fonts. List now: Theme
  default, Device font, Inter, Poppins, Fredoka (round), Oswald (tall / sporty), Exo 2 (futuristic), Merriweather (book
  serif), Playfair Display (elegant serif), Space Mono (typewriter), Patrick Hand (handwritten), Atkinson (legible).
  Cards (`.tcard.fcard`): a preview (theme colours, "Aa" + the sample message, wraps on 2 lines) + name + style + check.
- Cards changed size when a font was picked (the whole sheet's font changed, so every label re-wrapped). Now each card
  — preview and labels — is written in its own font, the name has one line (… + tooltip) and the style a fixed two
  lines. Also: the check circle was a `<span>` caught by the label's `flex:1` and took half the width (fixed).
  Shortened names that didn't fit at 360 px: "Device font" / fr "Appareil", fr "Thème", "Atkinson".
- Checked at 360 / 390 / 430 px (en + fr): all 12 cards the same size, no name cut, 0 size changes after 6 picks.
- Local DB: `pnpm seed` added the 61 missing translations (new texts since the last start); the two shortened French
  names were updated in place (the seed never overwrites existing texts).

## 2026-11-27 — Hero picture vanishing and fading in again after a partner switch (Safari)

- Owner: after the switch animation the hero picture disappeared and came back, "as if it loaded twice". Cause
  (`engine.ts` `swapHero`): at the end of the entrance, the inline `opacity:0`, the finished Web Animation and the
  inline `transition:none` were all removed in the same instant; Safari then ran the picture's CSS opening fade (1 s,
  .2 s delay) from "invisible" → it dropped to 0 and faded back in. Chrome started from the animated value, so it never
  showed there.
- Fix: the style is applied first (`offsetWidth`) with transitions still off, and they stay off on swapped pictures
  (only the very first picture uses the opening fade). The animation itself is unchanged.
- Measured (opacity every 40–50 ms through partner switches): Safari on the iPhone simulator before — at the end of
  the entrance 1 → 0 → back to 1 over ~1 s; after — no drop, two switches in a row; Chrome desktop + phone — no drop.

## 2026-11-27 — No zoom in the chat

- While the chat is open (`engine.ts` `lockZoom`, on open / close in `route()`): the viewport meta becomes
  `maximum-scale=1, user-scalable=no` (Android; on iPhone it also stops the automatic zoom-in when tapping the message
  box) and is restored on the site; iPhone Safari's `gesturestart` / `gesturechange` (pinch) are cancelled while it is
  open. `site.css`: `touch-action: pan-x pan-y` on the chat, its sheets, the photo viewer, the photo editor and the
  palette menu (no pinch / double-tap zoom; scrolling and swipes keep working). The rest of the site keeps normal zoom.
- Checked (emulated phone): home → normal viewport; chat opened from the site or loaded from a link → locked +
  `pan-x pan-y`; back on the site → restored. Finger scrolling of the conversation and long-press menu still work.

## 2026-11-27 — iPhone: website under the keyboard (again) · zoom in the photo editor

- Owner's iPhone screenshot: the website still showed between the message box and the keyboard (iOS keyboard and its
  autofill bar are see-through). Now, whatever the keyboard measurements, nothing of the site is behind the chat: while
  it is open the 3D phone canvas, top bar, main content, footer and back-to-top button are `visibility:hidden`, and the
  page's own background takes the chat's colour (`--chat-backdrop`, `engine.ts` `paintBackdrop`, on open and theme
  change). Checked: chat open → hidden + page colour = chat colour; back on the site → all visible again.
- Photo editor zoom (only there — the chat itself doesn't zoom), like WhatsApp: the picture itself grows past its frame
  over the whole editor screen, behind the toolbars (`.pe.zoomed`: stage overflow visible, toolbars float with a shadow),
  up to 5×, never leaving empty space at the edges. Pinch (the point between the fingers stays under them), one finger
  moves it when zoomed (not in drawing mode), two fingers in drawing mode (the stroke the first finger began is dropped),
  double-tap zooms in at that point (2.5×) / back out, Ctrl + wheel / trackpad pinch on a computer, a "2.5×" chip resets.
  Reset when switching photo, cropping, rotating or flipping; the sent photo is never affected. Done in `peView`: the
  canvas covers only the visible part and `src` is that part of the picture, so drawing / stickers / pointer stay
  exact. Checked (emulated phone, real multi-touch): pinch → canvas covers the whole editor (390×844), colour under the
  fingers unchanged; big drag → still no empty space; white line drawn at 2.5× is under the finger and stays on the
  picture after zooming out; pinch in drawing mode leaves no stray line; rotate resets.

## 2026-11-27 — Forwarding messages

- Message menu → **Forward** → "Forward to" sheet (`Site.tsx` `#fwdSheet`, `engine.ts` "Forwarding"): a preview of the
  message, search, the chats I can post in (team chat, accepted private chats, groups / channels where I can post,
  lounge / match rooms when allowed), up to 5, "Send (n)" (spinner while sending), toast "Forwarded to …" / per-chat
  errors. The copy is marked **Forwarded** (label on the bubble, `chat-messages.forwarded`, wire `fwd`).
- Server `forward` (`service.ts`): the source must be visible to the sender and its chat must allow it; each target goes
  through the normal send checks (who may post, banned content, picture / voice rights there, text-only rooms); one
  forward = one post for slow mode. Pictures / voice messages are copied as new files for the target chat (each chat's
  files are only readable by its people), fetched as the sender (their session, so the file's own access rule applies);
  not offered / refused when the media is locked, expired, or saving is off there. The team can always forward.
- Settings: back office → Chat settings → Private chats → **Forwarding** (`privateChats.forward`, default on); each
  group / channel → **Forwarding** (`chat-rooms.allowForward`, default on). Lounge / match rooms: always allowed.
- Strings en + fr (`chat.forward`, `fwd.*`). Checked with the two test accounts: text forwarded to 2 chats (both copies
  marked forwarded); photo forwarded with its own file (downloads, 200); photo into a group where the role can't post
  pictures → refused for that chat only; group forwarding off → refused by the server and no "Forward" in the menu; on
  → menu Reply / Copy / Forward / Report, picker, "Send (1)", toast, "Forwarded" label. All test messages deleted.
- Follow-up: **Forwarding** switch in the chat's own room settings too (owners / admins of a group or channel):
  `chatBackend.ts` room sheet (`d.forward`, under "Can read before joining"), server `roomFields` → `allowForward`
  (on unless turned off; new rooms on). Strings `rooms.forward` / `rooms.forwardHint` (en + fr). Two switches in a row no
  longer get a double gap. Checked with a temporary group owned by a test account: the switch shows checked, off + Save
  → the group reports forwarding off, on again → on; the temporary group was deleted.

## 2026-11-27 — Who can start a private chat with me (per member)

- New member setting `pmPolicy` (`members`, editable by the team in the record too): **Ask me first** (default = the
  request flow as before) · **Anyone can message me** (`chat-request` creates the chat already accepted, the sender's
  chat opens at once) · **Nobody** (new chats refused: "This member isn't accepting new private chats"; current chats
  stay). Blocking still wins; requests they had sent me are accepted as before.
- Members choose it in the chat's account panel ("Private chats", 3 options, saved at once — API `pm-policy`); the
  hello payload carries it (`me.pmPolicy`) and profiles carry others' choice (`pm`), so a person card shows: the usual
  request with a note · "{name} accepts messages from anyone" + **Message** · "{name} isn't accepting new private chats".
- Strings en + fr (`pm.policy.*`, `pm.openHint`, `pm.closedHint`, `pm.err.closed`). Checked with the two test
  accounts: options shown, "Anyone" saved; the other's card → "Message" → the private chat opens with the message box
  and they can write; "Nobody" → refused; "Ask me first" → a normal request again. Test chat / message removed.
- Fix (owner: "this voice or message can't be forwarded"): my earlier check covered text and a photo, not a voice
  message. Locally a voice forward worked, so the failure was the file copy step on the live server: it fetched the
  file from the server's own address (like the logo problem before), which can fail behind a host's network.
  `service.ts` `fileBytes` now reads the file straight from storage through the S3 plugin's own handler
  (`payload.collections[...].config.upload.handlers`, `createLocalReq`) — no network round trip; the old fetch stays as
  a fallback, and when both fail the server log says why (`[chat] forward: could not read …`). Checked: the handler
  reads a stored voice file (status 200, same size, valid WebM header); a recorded voice message and a photo forward
  with their own copies (download 200). Test messages removed.

## 2026-11-27 — Reactions shown in the chat list (like WhatsApp)

- A message remembers its latest reaction (`chat-messages.lastReact` {by, k, at}, set by `react`, cleared when that
  person takes it back; wire `lr`). The chat list (`engine.ts` `lastReaction` / `reactionLine`) shows it instead of the
  last message when it is newer and it's someone reacting to MY message or me reacting (others reacting to others aren't
  shown): "{name} reacted 🔥 to “…”" (groups / lounge), "Reacted 🔥 to “…”" (private chat — the name is the title),
  "You reacted 😂 to “…”", with the reaction's time and no tick. Never counts as unread; a new message takes over again.
- Strings en + fr (`chat.reacted`, `chat.reactedDm`, `chat.youReacted`). Checked live with the two test accounts in a
  group (the receiver on the chat list, never opening the chat): reaction shown at once, badge unchanged (40); taken
  back → the message again; new message → badge 41; my own reaction → "You reacted 😂 …". Test messages removed.

## 2026-11-27 — Chat list ordered by activity · after forwarding, open the first chat

- The chat list was in a fixed order (team chat, private chats, lounge, groups, match rooms). Now (`engine.ts`
  `renderRooms` + `roomLastTs`) it is sorted by the latest message, newest first, like WhatsApp: a chat you write or
  forward into, or that gets a message, goes to the top; chats without messages keep their order at the end; reactions
  don't move a chat. Rows that change place glide there (FLIP, .38 s; none with reduced motion).
- After forwarding: the first chosen chat that got it opens, replacing the conversation forwarded from in the history
  (`goChat(first, {replace: true})`), so Back returns to the chat list.
- Checked with the two test accounts: a message in the group moved it from 2nd to 1st on the other's list; forwarding
  from the group to the team chat → the team chat opens and is first; Back → the chat list. Test messages removed.
- Correction (owner): the partner (team) chat and the community lounge are priority chats and stay on top, as before;
  only the chats below them are ordered by latest message (`rank`: partner 0, lounge 1, others 2, then newest first).
  Checked: partner · lounge always first; a message in the group or the private chat moves that one above the other.
  (After forwarding, "takes the place" only concerns Back → the chat list; the list position follows the order above.)

## 2026-11-30 — Empty back-office fields: hidden on the site instead of placeholders

- Owner: "when something must come from the server and it's empty, don't show it (promo code, links…)". Before, an empty
  partner field showed a placeholder ("[BET PROMO CODE]", "[WELCOME BONUS]", "[PAYMENT METHODS]") and an empty sign-up
  link pointed at #join; the footer showed "[LOCAL GAMBLING HELPLINE]" / "[COMPANY / LICENCE DETAILS]".
- Now (`data.ts` no placeholders; `Site.tsx` `need()`; `engine.ts` `applySite`): parts that depend on a value carry
  `data-need="code bonus pay signup terms"` (shown if ANY is set, `!code` = only without a code) and are hidden on the
  first paint and again on each partner switch (open / close animated like the terms link was):
  no code → hero promo box, step 2 (steps renumber), code / copy in the code card; no bonus → the bonus row; no code and
  no bonus → the whole code card (the steps take the width); no payments → step 3's sentence; no sign-up link → both
  sign-up buttons; no terms link → the terms link; no buttons left → their row. Sign-up without a code reads
  "Sign up now" (`join.signupNoCode`). Footer: no helpline → `footer.rgNoHelpline`; no company line → not shown.
  Phone mock-up promo screen draws only what exists (partner name in place of a missing code).
- Chat rule fix: with no partner code, `SITE.promo` was '' and `indexOf('')` let every member post codes; now refused.
- Follow-up after a look in the browser: step 1 ("use our button") now needs the sign-up link too; with no link, no
  code and no bonus the whole "Your bonus" section and the menu's Bonus link are hidden (the phone's scroll turns skip
  it: `tailPose` ignores hidden sections).
- Checked locally (5 partners: 4 with nothing filled in, partner-5 with only a code): empty partners → no hero
  buttons / promo box, no bonus section, no menu link, no "[…]" placeholder anywhere; partner-5 → promo box, code card
  with code + copy, steps "1 Enter promo code DIVINT · 2 Make your first deposit", no sign-up / terms buttons. Switching
  back and forth updates it each time. Type-check passes. Still static text in Translations: "Join {bookmaker} with
  our promo code", "Your bonus in 3 steps".

## 2026-11-30 — Football matches from API-Football (live scores, upcoming, odds)

- Owner: matches, upcoming and live scores now come from api-football.com. Choices (asked): paid plan · competitions
  picked in the back office · matches typed by the team stay (other sports) · odds from one chosen bookmaker.
- `src/football/api.ts` (client: `x-apisports-key`, errors, quota from the answer headers) and `src/football/sync.ts`
  (in the server process, started in `onInit`, a pass every 15 s doing what is due): fixtures of the followed leagues
  yesterday → today + N days every 10 min; live scores (`/fixtures?live=<league ids>`) every 30 s only while a match
  is on / about to start, and matches that leave the live list fetched by id for their final score; pre-match odds
  (`/odds`, bookmaker, bet 1 "Match Winner") every 3 h; live odds (`/odds/live`, "Fulltime Result") every 60 s while
  live; each league's current season once a day. Low quota (< 300 left today) → no odds, live every 2 min; < 25 → pause.
- Written into the same `matches` collection (`source: 'api'`, `apiId`, `syncHidden`, `period`, team logos), so the
  board, the phone, match chat rooms and live push work unchanged. The hook doesn't broadcast each write
  (`context.footballSync`); the sync sends one `matches` broadcast per pass. `syncHidden` (finished + N hours,
  postponed / cancelled, league no longer followed, switched off) is the sync's; `active` stays the team's switch.
  Shared `ON_BOARD` filter used by the page, the chat snapshot, posting in match rooms and the dashboard.
- Board: team logos (`.team .badge.has-logo`, falls back to initials), "Half time" at HT (`match.halfTime` en + fr),
  order: team order, then live → upcoming (soonest) → finished.
- Back office → Matches: API-Football card (on/off, competitions, last update, calls left today, last error,
  Sync now) and a settings sheet (switch, competition search over `/leagues?current=true` cached a day, days ahead,
  keep finished hours, bookmaker from `/odds/bookmakers`). API rows carry an "API" badge, open read-only except order
  and "On the site", and can't be deleted (they would come back). Global `football-settings`; key `API_FOOTBALL_KEY`.
- Checked against a local stand-in answering in API-Football's format (no key yet; the docs site refuses automated
  reading, so field names follow the v3 format and must be confirmed with the real key): the sync made the expected
  calls; live match → score / minute / live odds, upcoming → Bet365 1·X·2, finished kept, postponed never added; the
  open page updated without reload (goal, 69' → 70'); switched off → the cards left the page within 16 s. Test rows
  deleted, settings reset. Type-check passes (ESLint can't start: `@eslint/eslintrc` missing).

## 2026-11-30 — API-Football with the real key (Free plan) · board: 5 matches + "All matches" page

- Real key checked: account is on the **Free plan** (100 calls/day). Free refuses current seasons by league ("try 2022
  to 2024") and dates beyond yesterday → tomorrow; it answers fixtures by date, odds by fixture / date, live scores and
  live odds. Field names confirmed against real answers (status short / elapsed, timestamp, logos, goals, live odds
  "Fulltime Result" id 59 Home / Draw / Away + suspended, pre-match bet 1 "Match Winner").
- Sync changed (`src/football/sync.ts`, `api.ts`): fixtures by date (one call per day of the window, filtered to the
  followed leagues; no season needed), pre-match odds per match (`/odds?fixture=`, a few per pass), plan + calls left from
  `/status` (free of charge) every 30 min. **Economy mode** when the plan has ≤ 150 calls/day: fixtures every 6 h,
  window capped at tomorrow, live every 5 min, odds for the next 10 matches once a day, no live odds; per-minute limit
  respected (`FootballBusy`: the rest waits for the next pass). Each step on its own (one refused call doesn't stop live
  scores; a refused day keeps the days that worked). The timer calls the current code (dev reloads). Back office card
  shows the plan and explains economy mode.
- Checked live: Premier League + U17 World Cup followed → 17 matches (4 live incl. half time, 4 finished incl. PEN,
  9 upcoming), real flags / logos; Coventry v Ipswich has Bet365 odds via `/odds?fixture=` (2.38 / 3.50 / 2.88).
- Board: a match with no odds shows no odds row (board + 3D phone), as asked earlier (empty server data → hidden).
- Home board: the first 5 matches of the chosen tab (`BOARD_MAX`) + "See all matches (n)" → **All matches page**
  `/<locale>/matches` (route + metadata; `renderSite(locale, undefined, 'matches')`; engine.ts "All matches page"):
  opens over the site like the chat (own address, refresh-safe, Back returns to the same scroll position, Esc), filters
  search · status chips with counts (all / live / upcoming / finished) · sport · country · competition (each offers only
  what the previous leave; kept in the query `?sport=&status=&country=&league=&q=`, shareable), grouped by competition
  (logo, country, count), "Clear filters" when nothing matches, live updates. Matches get `country` + `leagueLogo`
  (sync fills them; wire `co` / `ll`). Strings `board.seeAll`, `mp.*` (en + fr).
- Checked in the browser: home 5 cards + "See all matches (17)"; Football tab → page opens with sport=football;
  Live → 4; England → 0 with chips; search "argentina" → 1; Clear filters; Back → home at the same scroll (3524 px);
  direct /en/matches loads open (title "All matches · OddsClub"); Event chat from the page → chat, close → back on
  the page. Type-check passes.
- Local database now follows Premier League + World Cup U17 with Bet365 (test choice — change in the back office).
- Follow-up (owner: "why not their real icons?"): the chat list's match avatars (two badges) and the 3D phone still used
  initials. Now one helper `teamBadge(name, logo)` for board cards and chat room avatars (room row cache key includes the
  logos), `.badge.has-logo` styles generalised; the phone draws logos too (`logoImg`, `crossOrigin='anonymous'` —
  media.api-sports.io sends `access-control-allow-origin: *`, so the WebGL texture stays usable; initials until loaded).
  Checked: 17/17 match rooms show both logos (real flags), no errors on the home page with the phone.
- Owner asked whether only 2 competitions are available: no — that was the test choice. Any competition can be added in
  the back office; with fixtures fetched by date, more competitions cost no extra calls.
- Fix (owner screenshot "Cannot read properties of null (reading 'localeCompare')" in the back office): API-Football's
  `/odds/bookmakers` lists one bookmaker without a name (id 37, `name: null`); sorting crashed the bookmaker picker. Nameless
  bookmakers (and leagues) are now left out (`actions/football.ts`). Checked on the saved real list: 32 bookmakers.

## 2026-11-30 — Owner's biography page (/<locale>/about) + back office → Biography

- Request: a page for the owner's biography (AVIT BURUNDI), keeping the site's design. The owner's brief described a
  separate 12-page site (navy/gold, own admin); built instead as ONE page on this site in its design, with all 12 topics
  as sections, editable in the back office.
- Data: global `biography` (`src/globals/Biography.ts`): enabled, name, fullName, photo, headline, intro, facts[],
  sections[] {slug, layout, visible, title, body, items[{title, meta, text}]}, photos[] {image, caption}, contacts[]
  {kind email/telegram/phone/whatsapp/website, label, value}; every text per language (`localizedText`). Layouts: text
  (paragraphs + checklist), timeline, cards, chips, list (label → value), quotes, gallery, contact. Seeded once
  (`src/seed/biography.ts`) from the owner's text, English + a French translation; never overwritten afterwards.
- Page: `src/site/bio-data.ts` (per-language view, default-language fallback, empty parts left out: an item without
  text, a gallery without photos…; contact links only for safe forms: mailto, t.me, tel, wa.me, https),
  `Site.tsx` BioPage (sticky bar with Back + section links, profile with photo / initials, facts, sections), route
  `src/app/(frontend)/[locale]/about` (title = name — headline, description, Person JSON-LD), engine.ts "Biography page"
  (a page over the site like All matches: own address, Back to the same scroll, Esc, section links scroll inside it).
  Menu link "About" (desktop) + footer link "About · AVIT BURUNDI" (all sizes; the menu hides text links on phones).
  Off in the back office → no page (404), no links. Strings `nav.about`, `bio.tocAria` (en + fr).
- Back office → Biography (`views/biography.tsx`, `actions/biography.ts`, editors): profile (on/off, names, headline,
  intro, portrait upload), facts, sections (add / reorder / show-hide / edit in a sheet whose item fields follow the
  layout), gallery (multi-upload, captions, remove), contacts. Photos: ≤ 1600 px WebP, EXIF/GPS removed, saved at once.
- Page headers of the page-panels (All matches, Biography) are now solid (content showed through).
- Checked: /en/about and /fr/about 200 with their titles; desktop + phone screenshots; section links scroll inside;
  contacts → mailto / t.me / tel links; menu "About" → page → Back to the same scroll (1500 px); no gallery section
  while there are no photos; /admin/biography builds (→ sign-in). Not checked: the editor itself (needs a login).
- Fix (owner pasted a dev error at `(backoffice)/layout.tsx` `<script dangerouslySetInnerHTML={{ __html: themeInitScript }}>`):
  React 19's dev warning "Encountered a script tag while rendering React component" when the back office layout
  re-renders in the browser (hot reload / navigation; my menu edit triggered it). As the Next.js guide "Preventing flash
  before hydration → Themes" recommends, the theme script now comes from `useServerInsertedHTML` with a once-only flag
  (`src/backoffice/components/theme-init-script.tsx`): still in the first HTML's <head> (checked: once, before any
  content) so the saved light / dark applies before the first paint (checked with theme=dark → <html class="dark">), and
  never re-created on the client (no warning during several hot reloads). Dev-only message; production was unaffected.

## 2026-11-30 — Biography page for the owner (/<locale>/about)

- Owner's profile text → one page in the site's own design (not the separate navy/gold site the brief describes).
  Global `biography` (`src/globals/Biography.ts`): enabled, name, fullName, photo, headline, intro, facts, sections
  [{slug, layout: text|timeline|cards|chips|list|quotes|gallery|contact, visible, title, body, items[{title, meta, text}]}],
  photos [{image, caption}], contacts [{kind: email|telegram|phone|whatsapp|website, label, value}]; every text per
  language. Seed (`src/seed/biography.ts`, only when empty): the owner's 12 topics, English + French translation.
- Page: `src/site/bio-data.ts` (per-language view; empty items / sections / contacts left out; safe contact links
  mailto / t.me / tel / wa.me / https only), `Site.tsx` BioPage (panel like All matches: sticky head with Back + section
  links, portrait or initials, name, headline, intro, facts, sections), route `/[locale]/about` (metadata from the
  biography, Person JSON-LD; 404 when switched off), engine.ts "Biography page" router, menu link "About" (desktop) and
  footer link (all screens). Styles `.bio-*` (section wrapper classes `is-<layout>`).
- Back office → Biography (`views/biography.tsx`, admin page, `bioSchema` in forms.ts, menu entry) was written in a
  parallel session. This session overwrote that session's `actions/biography.ts` by mistake (no copy existed) and
  rebuilt it to the editor's contract: saveBiography (texts, sections, contacts, captions), setBioPortrait (FormData |
  null), addBioPhotos (several files, returns count), removeBioPhoto(index); photos ≤ 1600 px WebP, EXIF removed,
  replaced / removed photos deleted from storage. Needs a check by whoever wrote the editor.
- Checked (server HTML; the test browser was in use by the other session): /en/about title "AVIT BURUNDI — …", panel
  open, 11 sections (gallery hidden without photos), contact links mailto / t.me / tel ×3, menu + footer links, Person
  data; /fr/about section titles in French. Opening / closing from the menu and Back not re-tested in a browser.
- Owner: "in the biography I don't see the field or the way to add [Kirundi]". The editor shows one box per site
  language, and only en + fr exist (Kirundi lives in Translations → Add language, which wasn't obvious). Added a
  **Languages** card at the top of Biography: the languages with "hidden on the site" marks + **Add a language**
  (presets Ikirundi `rn`, Kiswahili `sw`, Ikinyarwanda `rw`; same `addLanguage` action as Translations: added hidden,
  so the biography can be written in it first). After adding, every text gets the new box at once.
- (Earlier in the session another Claude session, "oddsclub-3d", briefly rewrote `actions/biography.ts` and duplicated
  `bioSchema` in `forms.ts`; by now both are back to this version — one schema, type-check clean.)

## 2026-11-30 — Merged the online database into the local one (nothing lost)

- Owner: two databases (local MongoDB and online Atlas) with data they don't want to lose → merge. Chosen target: **local
  only** (online untouched); keep all 26 local-only chat messages; local API matches stay.
- Both had been exported today (`seed-data/snapshot-previous` = local 20:26, `seed-data/snapshot` = online 20:28 — `.env`
  was switched to Atlas at 20:27). Same chat master key (4e3c452c). Backups (git-ignored) in `seed-data/backup-2026-11-30/`:
  `local-before-merge`, `local-just-before-merge` (fresh export right before writing), `online-2026-11-30-2028`.
- Overlap: thousands identical; 12 records differed on both sides. Rule: a record only online → inserted (same ids);
  in both → online's value wins where set, local keeps fields online lacks (newer features); texts matched by key, per
  language; nothing deleted; online push subscriptions NOT copied (a dev server must not notify real users' phones).
  Online won: 1xBet promo DIVNT / sign-up / terms / bonus texts, logo + tab icon, EN/FR flags, "Member" role rights,
  2 members' passwords, chat rules ids. Local kept: biography, Kirundi, API-Football settings + 20 matches, 118 new texts,
  chat room "allow forward", members' new chat settings.
- Result (dry run first, then applied, re-check = nothing left): members 26→30, chat messages 4547→4592, chat pictures
  8→35, voices 11→15, chat requests 0→3, chat keys 5→8, media 19→25 (files are in the shared R2 bucket), translations 764.
- Note: `.env` points at Atlas now (local line commented); switch it back to use the merged local database.

## 2026-11-30 — Is API-Football crashing Render (free tier)? · sync retry fix

- Owner asked whether API-Football makes the Render free tier keep crashing. Findings: the API now answers
  "Your account is suspended, check on https://dashboard.api-football.com" (every call fails). The online database
  (export 20:28) had no `football-settings`, so on Render the sync is off: no API calls, one small settings read / 15 s.
  A fixtures-by-date answer is small (224 fixtures earlier today, a few hundred KB). → Very unlikely to be the crash
  cause; Render's logs / events (e.g. "Ran out of memory (used over 512MB)") are needed to know.
- Bug found (`src/football/sync.ts`): `due('fixtures') || !S.track.size` re-fetched fixtures every 15 s whenever nothing
  was tracked (after a restart while calls fail, or leagues without matches) — ~16 calls/min per server; several dev
  servers ran with the key today. Now fixtures only when due (10 min / 6 h economy; a restart or switch-on makes them due
  once), and a refused account (suspended, wrong key, plan access) pauses the sync for an hour (`pausedUntil`; Sync now
  still tries at once). Possibly related to the suspension — only the API-Football dashboard can tell.

## 2026-12-01 — Render free tier crash: out of memory (cause found, fix = start command)

- Owner's Render deploy log (commit 07b4b0b): build OK, "service is live" 08:01:11, then `ELIFECYCLE Command failed.`
  at 08:01:31 with **no error** and "Instance restarted" → the process was killed from outside = over the 512 MB limit.
  No API-Football activity in the log (not the cause).
- Measured locally on a production build (`pnpm build` + `pnpm start`, local DB): pnpm 98 MB + cross-env 38 MB +
  next-server 162 MB at start → 285 MB after the main pages → **495 MB after ~40 views and still climbing ≈ 630 MB total**.
  Same load with Next started directly and `--max-old-space-size=256`: **163 → 250 → 271 MB total, flat after 100+ views**,
  every page 200. Not a leak: Node doesn't collect until it thinks memory is short.
- Fix (Render → Settings → Start Command): `NODE_OPTIONS="--no-deprecation --max-old-space-size=256" node node_modules/next/dist/bin/next start`
  (written in docs/DEPLOYMENT.md, Option C). Raise to 320 if "JavaScript heap out of memory" ever appears.
- Follow-up: with the new start command the instance still restarted ~35 s after "live" (Bad Gateway). Re-measured
  under Render's conditions (seed on, API-Football sync on, 256 MB cap): peak 238 MB over 45 views, never died →
  memory unlikely now. Suspect: Render's health check on `/en` (heavy page: Atlas connection + Payload start + seed on a
  cold start, tiny free CPU) times out → Render restarts the instance in a loop; pnpm's "ELIFECYCLE Command failed" is
  also what a deliberate stop prints. DEPLOYMENT.md now recommends `/robots.txt` (static) as health check path.
  To confirm: Render → Events shows "health check failed" vs "out of memory".

## 2026-12-01 — Back office: instant navigation with skeleton placeholders

- Owner: moving to another back-office page waits until it has loaded on the server, so people think it's stuck. Fix
  (Next.js `loading.tsx` convention): `app/(backoffice)/admin/(app)/loading.tsx` shows a placeholder at once while the page
  loads; the sidebar / top bar stay. It picks the shape from the address (`src/backoffice/components/page-skeletons.tsx`):
  dashboard → stat cards + chart; settings, biography, profile, account and detail pages (a partner, member, group) →
  form cards; lists → search bar + table rows. Same file re-exported in `partners/`, `members/`, `groups/`, `settings/`
  so moving within a section (list → one item, settings → site / chat) is instant too (a boundary only appears where the
  changing part of the address starts). Screen readers hear "Loading…" (role=status).
- Checked: type-check, production build. Not clicked through (the back office needs a login).

## 2026-12-02 — Several server processes with Redis (optional)

- Owner is buying a VPS (4 vCPU, 8 GB) and asked for Redis + several Node processes. Off unless `REDIS_URL` is set. Guide: `docs/SCALING.md`.
- New `src/chat/cluster.ts` (pub/sub, shared values, locks) and `src/chat/media-lock.ts` (pure rules moved out of media-policy).
  hub: audiences are data instead of functions; presence merged across processes. Also shared: slow mode, albums, caches,
  conversation-key forgetting (key cache now on globalThis), online marks, push "is watching". Lock: football sync, clean-up, seed.
- Presence sent the whole online list to every tab on every change (grows with users²): now `peersDelta`, changes only.
- Checked: type-check, production build, 12 two-process tests (audiences, media locks, takeover, outage…), two `next start`
  instances on a throwaway database. With a STAND-IN for ioredis, not the real package or a real Redis; no browser
  click-through, no load test. ESLint can't run (`@eslint/eslintrc` missing).
- Owner: `pnpm add ioredis`, then the check in docs/SCALING.md.
- Later the same day: owner installed ioredis 6.1.0. Two-process checks repeated with the real package and real Redis 7.4
  (password, process joining, Redis frozen / stopped / restarted). Found: a frozen Redis delayed sending by seconds → 1 s
  timeout, then shared values are skipped for 5 s.
- Load test added: `src/scripts/load-test.mjs` (`pnpm load-test`), `load-test-clean.ts` (`pnpm load-test:clean`), guide
  docs/LOAD-TEST.md. Tried on the owner's Mac (production build, one process, no Redis, throwaway database with default
  content): 600 people, 10% posting every ~15 s, all limits respected (messages p95 37 ms, 16.8 Mbit/s); NOT a figure for the VPS.
  One earlier 50-person run lost 8 streams while an Xcode test was running; not reproduced, cause not established.
  Server killed mid-test is detected; clean-up removes only tagged data (tested).

## 2026-12-02 — Storage setting in the back office (this server / Cloudflare R2 / other S3 services)

- Owner: choose in the back office whether uploads are kept on the VPS (100 GB disk) or on a storage service; the owner uses
  Cloudflare R2 (R2 is the default choice in the form). New `src/storage/` replaces `@payloadcms/storage-s3` in payload.config
  (that package is no longer imported: can be removed). Global `storage-settings`, page Settings → Storage (owners), guide docs/STORAGE.md.
- Owner installed `@aws-sdk/client-s3@3.1176.0` and `@payloadcms/plugin-cloud-storage@3.94.1`.
- Checked (production build, throwaway databases, Adobe S3Mock as the S3 service): 25 engine checks (disk + S3, ranges, ETag,
  replace, delete, move, public address, older files, keys encrypted), browser click-through (wrong bucket refused, add, switch,
  real wallpaper upload into the bucket, move, edit keeps the key, remove rules), stress (12 MB file, 20 uploads + 60 downloads
  at once, service frozen). Real Cloudflare R2 from .env: an existing production file read through the new code, and a test
  file written / read / deleted.
- Found and fixed while testing: a frozen service hung pages and uploads forever (now ~20 s then an error); a failed upload
  left a record without its file (now removed).
- Not done: a real Backblaze or other provider; replacing a file during an outage leaves the record pointing to the new
  (missing) name. Throwaway databases oc_storage_test_tmp / _tmp2 still exist locally (deleting was refused).

## 2026-12-02 — VPS security plan

- docs/VPS-SECURITY.md: order of work before going online (provider panel, SSH key, script, Cloudflare, Atlas/R2, app,
  backups). deploy/vps/harden.sh: Ubuntu 24.04 first setup (updates, users deploy/oddsclub, SSH key-only/no root,
  ufw with 80/443 from Cloudflare only, fail2ban, auto security updates, sysctl, swap, journald cap).
- Only syntax-checked so far: it runs for real on the VPS.

## 2026-12-02 — VPS setup A to Z

- docs/VPS-SETUP.md: the whole path from first SSH login to the site online (steps A–L, daily commands, troubleshooting).
- deploy/vps/setup-server.sh (Node 22 from NodeSource, pnpm 10.33.0, git, Nginx, folders /srv/oddsclub/{releases,shared},
  read-only GitHub deploy key, systemd service, Nginx with Cloudflare real IP + origin certificate),
  deploy/vps/deploy.sh (= `oddsclub-deploy`: build in a new release folder, switch, health check on /robots.txt,
  automatic rollback, keeps 3; `--rollback`), oddsclub.service (sandboxed, 127.0.0.1:3000, heap 2 GB),
  nginx-oddsclub.conf (drops unknown hosts / bare IP, SSE location for /chat-api/stream, hidden files 404).
- The GitHub repository is public (no secrets found in history); suggested making it private.
- Scripts syntax-checked only; first real run on the VPS.

## 2026-12-03 — Goals and cards live in the match chat (API-Football)

- Owner asked: goals and cards posted in each match's chat room in real time. `src/football/events.ts`: each goal
  (normal / own goal / penalty) and card (yellow / red / second yellow) becomes a chat message with an `event` (json) and
  no author or text; the browser draws it as a line across the conversation (minute, icon, scorer + team, assist, score
  chip) and as the chat list preview (⚽ 49' Mateta (Crystal Palace) · 0–1). Translated in the browser (`ev.*`, en + fr).
- Comes with the live-scores step (every 30 s on paid plans): uses the live list's events when present, else
  `/fixtures?ids=` (20 matches a call; checked: answers by id carry `events`, answers by date don't). Economy plans only
  ask when a score changed. Finished matches' last events come with the final fetch.
- API corrections: same kind + team within 5 min → message corrected in place; an event missing twice in a row → a goal
  is marked "Goal disallowed", a card is removed; given back → restored. Score chip only when certain (one new goal in
  the pass and the totals agree). Missed penalties and shoot-out kicks are skipped.
- Events don't count as unread, don't add to the board's "Event chat · n", aren't in Moderation or the dashboard's
  message counts. Back office → Matches → API-Football: switch "Goals and cards in the match chat" (on by default).
- Fixed on the way: in the chat list a guest saw a "sent" tick on authorless messages (null === null).
- Checked: 12-step replay of a real match (Chelsea 2–1 Crystal Palace, 2 Dec) on a throwaway database; end to end with
  a fake API-Football playing a live match through the real sync: the goal appeared live (no reload) within one poll,
  VAR take-back after 2 polls; desktop, phone, WhatsApp theme. Not yet seen with a real live match (none during the
  session). Throwaway database `oc_events_test_tmp` left locally.

## 2026-12-03 — Match history, pre-match odds and full match statistics (API-Football on demand)

- Owner asked: list the stored matches with filters and a limit (site + back office), keep pre-match odds, show full
  statistics; then redirected the design: call API-Football **on demand** with the database as the cache (no scheduled backfill).
- Matches gain `preOddsHome/Draw/Away` (copied at kick-off), `details` + `detailsAt` (`src/football/details.ts`: round,
  venue, referee, HT/ET/pens, 18 team statistics, line-ups with ratings / goals / cards, timeline); indexes on startsAt, status.
- `src/football/ondemand.ts`: `matchDetails` (1 call when a match is opened and its details are missing or stale) and
  `olderResults` (older days when the history runs out; cursor in football-settings). Budget 20 calls/min, nothing when the
  quota is low, deduplicated. `src/football/history.ts`: filters (status, sport, country, competition, dates, text).
- Site: All matches → Finished lists every finished match by day, 24 at a time, "Load more" / "Load older matches";
  "Match stats" on API matches opens a panel (score, HT, venue, referee, odds before kick-off, timeline, statistics bars,
  line-ups). Strings `md.*`, `st.*`, `mp.more/older/retry` (en + fr).
- Back office: Matches → History (`/admin/matches/history`: filters, 50 a page, "Fetch 3 older days") and a match page
  (`/admin/matches/<id>`: everything stored, "Refresh from API-Football"); "Details & statistics" in each match's menu.
- Fixed while testing: the history walk skipped yesterday; the browser served a cached partial page after "Load older"
  (partial pages are now `no-store`); team crests in the panel were mis-positioned; unused substitutes showed a 0.0 rating.
- Checked on the throwaway database with a fake API-Football (6 days of matches, plan refusal further back): paging, end of
  history, one call per opened match then served from the database, Refresh, settings save keeps the cursor; screenshots
  desktop + phone, back office. Not yet run against the real API for older dates (the plan decides how far back it goes).
  A test staff account `tester@example.test` exists only in the throwaway database `oc_events_test_tmp`.

## 2026-12-03 — Finished matches leave the board and the chat at the final whistle

- Owner asked: finished matches filtered out of the chat, only found in the history. `ON_BOARD` / `onBoard`
  (`src/chat/data.ts`) now also require `status != ft`, so a finished match (API or manual) leaves the board, the chat list
  and its room (posting refused) as soon as it's finished; it stays on the Results page and back office → Matches → History.
  The "Keep finished (hours)" input is gone from the API-Football panel (the field stays; the sync still uses it to mark
  matches hidden). The back office Matches list still shows finished matches until the sync hides them (to fix a score).

## 2026-12-03 — Chat list: Matches tab · Match stats: tabs

- Owner asked: the chat list's All tab without match rooms, and a tab for matches. Tabs are now All (lounge, partner,
  private chats, groups, channels) · Matches (every match room, live first) · Live · Upcoming (match rooms only; they no
  longer include the lounge). The Matches tab shows a count of unread messages in match rooms; an empty tab says so
  (`chat.filter.none`). Opening a match room from elsewhere (board, link) switches the list to Matches (`inRoomTab`,
  `setRoomFilter` in engine.ts). Strings `chat.filter.matches`, `chat.filter.none` (en + fr).
- Match stats panel: Statistics · Timeline · Line-ups are tabs (only those with data; arrow keys move between them; the
  last tab chosen is kept). Line-ups on phones (≤ 640 px): one team at a time with a home / away switch; wider screens
  keep both side by side.
- Checked on the throwaway database (desktop + phone): tab contents, finished match absent from the chat, board link →
  Matches tab, tabs and team switch, choice kept on reopening. No errors in the page.
- Follow-up (owner: "why not the same component?"): the panel's tabs had been written separately, without the chat's
  animation. Now one component, `Seg(box, onPick, {tabs, value})` in engine.ts (the chat's `.seg` + `LiquidPill`), drives
  the chat list filters, the Statistics / Timeline / Line-ups tabs and the phone's home / away line-up switch; the panel only
  sets the `--c-seg-*` colours to the site's. The pill is placed again when its box shows or resizes (ResizeObserver), so it
  is right in a tab that was hidden. The duplicate tab code and CSS are gone. Checked: the pill glides on all three.


## 2026-12-03 — Hero: live & upcoming matches rail

- Owner asked for matches in the hero, prominent, leading to the matches section, without breaking the hero. The old
  ticker line is gone; under the headline there is now a "Live & upcoming" rail (`#hRail` in Site.tsx, rendered by
  `updateTicker()` / `heroRailShow()` in engine.ts from the board's live data `LIVE.matches`, so it updates with every
  'matches' broadcast). Up to 6 matches, live first then by kick-off; each card shows status/minute, league, crests,
  score or kick-off time, and 1 X 2 odds when there are some. Every card and "All matches" go to `#matchday`. Hidden
  when nothing is live or upcoming.
- Desktop: one card at a time in the hero's bottom-right corner (the bonus button and promo code share that bottom row,
  so two cards did not fit); it changes every 6 s, with dots to pick one; it pauses on hover/focus and does not rotate
  with reduced motion. `.hero.has-rail .hero-foot` keeps room for it. Short screens (≤ 780 px tall) hide the odds row.
  Phones (≤ 760 px, or ≤ 1100 px portrait): a sideways-scrolling strip of every card plus an "All matches" card.
- Strings `hero.rail`, `hero.railLive`, `hero.allMatches`, `hero.railAll`, `hero.railAllSub`, `hero.railShow` (en + fr)
  replace `ticker.*`.
- Checked on the throwaway database at 1440×900, 1280×720 and phone: no overlap with the headline, the bonus button or
  the promo code; rotation, dots and card → #matchday work; no errors in the page.
- Follow-up (owner): the 3D phone's Live screen features the most popular match: live first, then the most people in
  its chat room right now, then the team's board order; an upcoming one when nothing is live (`heroMatches()`, also used
  by the rail, so both rank the same way). The phone's match cards are clickable: a tap/click (not a drag) on a card goes
  to the matches section the way the menu links do (Lenis + the phone's travel pose, `goToSection()`, now shared with the
  anchor links) and that match's board card glows briefly (`goToMatch()`, `.match.hit`). The hit test casts a ray onto
  the phone's screen and reads the card under it (`__phoneHit`, card rectangles recorded while drawing); hand cursor over a
  card. Rail cards do the same. The rail's red dot shows only when something is live.
- Checked on the throwaway database (1440×900 + phone, touch): 4 cards found on the screen, hand cursor, tap → board,
  right card lit; with every match switched to upcoming the phone shows the next upcoming one. No errors in the page.

## 2026-12-03 — Hero: match cards circling the 3D phone (replaces the corner rail)

- Owner chose, after mock-ups (corner card, card under the phone, small pills on a ring, cards beside the phone): the
  board's real match cards circling the phone. Small pills were rejected ("don't look like real matches"). The phone stays
  as it is.
- `#hRing` + `#hRingAll` in Site.tsx (after the drag zone); engine.ts "Hero ring": `updateTicker()` builds up to 6 cards
  with `matchCard()` (the board's component, without its chat / stats buttons), ranked by `heroMatches()` (live, then
  people in the room, then board order). `heroRingGeo()` / `heroRingPlace()` / `heroRingTick()` put them on a tilted
  ring: far side smaller, fainter, softly blurred; under the phone's canvas (z-index 2 < 3), so the phone covers what
  passes behind it. Desktop: centred on the phone as drawn (`window.__phoneBox()`, its projected 3D outline, followed
  smoothly), "All matches" just under the phone. Phones: a tighter ring behind the phone (it covers the cards), "All
  matches" in the flow under it, then the headline.
- Turns one card's place every 6 s; held while a card is pointed at or focused and while the phone is dragged; not with
  reduced motion. Keyboard: each card is a link (Tab, Enter / Space); a card reached with the keyboard turns to the front
  (not on click: it must stay under the pointer). Click → `goToMatch()` (matches section like the menu links, card glows).
- Removed: the corner rail (`.hrail` / `.hrc` CSS, `heroRailShow`, dots, the phone strip) and the strings
  `hero.railLive`, `hero.railAll`, `hero.railAllSub`.
- Checked on the throwaway database at 1440×900, 1280×720, phone (touch) and with reduced motion: ring turns (still with
  reduced motion), card click / Enter → board + right card lit, "All matches" clear of the phone and the bonus button,
  no errors in the page. Bugs found and fixed while testing: the ring followed the phone's tilt under the pointer, and
  a click's focus turned the card away before the release.
- Follow-up (owner: "on mobile make the side cards tappable too"): the phone's drag zone is wider than the phone, so the
  card edges showing beside it were under the zone. A tap there (Draggable onClick) now checks with a ray whether it hit
  the phone itself (`window.__phoneAt`); if not, the ring card under it (`ringCardBeside`) opens its match. Dragging from
  anywhere in the zone still switches partner. Desktop: hand cursor over those cards, and the ring holds while one is
  under the pointer. Checked on phone (touch) and desktop: side tap → the right match, tap on the phone body → nothing,
  drag → next partner, no errors.
- Follow-up (owner): the ring turns faster on phones: one card's place every 4 s (first 3 s; owner: a
  bit slower; desktop stays 6 s), `RING_SECS` in
  engine.ts.

## 2026-12-03 — Group join questions + badges; back-office editor for the default chat theme

Owner's choices: answer to join; per question the owner picks no badge / badge for admins / badge for everyone; questions
are a choice or a short text (≤ 30 chars); the theme editor covers the default OddsClub chat theme only.

**Join questions** (`src/chat/questions.ts`, shared by chat and back office)
- `chat-rooms.questions` (JSON, ≤ 8: text, choice/text, options, required, badge) and `chat-room-members.answers` (JSON,
  `{questionId: answer}`). Leaving deletes the membership, so the answers go too. Ids are kept on edit, so answers stay.
- Join (`group-join`) checks the answers (required, valid choice, length, banned words). Ask-to-join rooms: the answers
  travel with the request; the owner / admins / team see them in Members (chat and back office). `group-answers` lets a
  member (or someone waiting) change theirs.
- Members who came in another way (invite link, "Add all members", joined before a question existed) read the room but
  can't post until they answer the required questions (gate in the composer, "Answer" button). Owner, co-admins and the
  team never have to.
- Badges: `roomsFor` sends each viewer only the badges they may see (`everyone` to readers, `admins` only to admins),
  shown next to names in messages and in the members list.
- Editors: room settings in the chat ("Questions to join") and a "Questions to join" card on the back-office group page
  (`views/group-questions.tsx`), checked again by `cleanQuestions` on the server. Answer sheet `#answerSheet` in Site.tsx.
- New strings `qe.*`, `qa.*`, `groups.gate.answer`, `groups.answer`, `rooms.err.q.*` (en + fr): run the seed to add the
  French ones to the database.

**Chat theme editor** (`src/chat/theme.ts`, back office → Community → Chat theme, `/admin/settings/chat-theme`)
- About 80 values in 7 sections: brand colours, chat list, header, bubbles (colours, roundness, shadow, width, padding,
  reactions), text (fonts, title style, 7 text sizes, line spacing), wallpaper (colour, pattern, size, centre circle, date
  labels), layout (avatars on/off + size, names on/off, spacing, list width, message field and menus).
- Stored in `chat-settings.chatTheme` (hidden JSON, only the changes). `loadSite` → `themeCss()` → `<style id="ocTheme">`
  `[data-ct="oddsclub"][data-ct]{…}` from render-site.tsx; every value is checked (colour pattern, numbers clamped, choices
  from a list), so nothing else can reach the CSS. Other themes and members' own font / bubble / wallpaper picks are
  unaffected.
- New CSS variables in site.css with today's values as fallbacks: `--fs-msg --lh-msg --fs-name --fs-meta --fs-room
  --fs-last --fs-head --row-gap --group-gap --av-size --av-show --name-show --bubble-max --bubble-max-px --bubble-pad
  --side-w --ring-show`.
- Live preview: the page frames the real chat (`/<lang>/chat/lounge?theme-preview=1`, scaled from 1280×800 or 390×780);
  in that mode engine.ts uses the OddsClub theme without the browser's own picks (not stored) and applies the CSS sent by
  the page with postMessage (same origin only). Reset per value, "Back to defaults", "Undo changes", unsaved-changes warning.
- Also: the answer sheet now follows the member's theme / font (`setThemeAttr` / `FONT_SCOPES`); the back-office menu
  no longer highlights "Chat settings" on "Chat theme" (exact path match).

**Checked** on the throwaway database (server restarted for the new fields): API (bad questions refused, join without /
with wrong answers refused, badges per viewer, request answers seen by the owner, posting blocked until answered);
browser: answer sheet, error, join, badges in messages, owner's member list, room-settings editor; back office (a
throwaway moderator in the test DB): questions card add / save / empty-question error, member answers, theme page,
live preview (colour, text size, circle), save → public site gets the style. No page errors. Fixed while testing: desktop
preview showed the phone layout (now a real width, scaled), hydration warning on "last saved", badge dropdown overflow.

## 2026-12-03 — Blocked words per group / channel

- Owner asked: a group's / channel's own banned words, set when creating or editing the room, like the site-wide list.
- `src/chat/words.ts` (new, shared): `hitsWord()` (the site list's matching, moved out of service.ts: case, spaces,
  punctuation and l33t ignored; words in other alphabets matched as written), `cleanWords()` (one per line / commas,
  duplicates out, ≤ 100 words of ≤ 40 chars), `roomWords()`. The site-wide check in `checkText` now uses it (same result).
- `chat-rooms.bannedWords` (JSON list). Set from the chat's room settings ("Blocked words", create and edit, `#rsWords`)
  and the back-office group form (`#g-words`, also in the new-group dialog). `roomFields` only changes it when sent.
- Enforced in `prepareSend` for group rooms (so messages, picture captions and forwards into the room), for everyone but
  the team (as with the site list): "This room doesn't allow one of the words in your message." Only the room's admins
  receive the list (`GroupView.bannedWords`).
- Matching is by letters inside the message (like the site list): "ref" also blocks "referee" or "prefer".
- Strings `rooms.words`, `rooms.wordsPh`, `rooms.wordsHint`, `rooms.err.blockedWord` (en + fr; seed for the French).
- Checked on the throwaway DB: admin saves the list (chat + back office, duplicates removed), member's "Chelsea",
  "c h e l s 3 a", "REF" refused, other text and other rooms fine, members don't receive the list.
- Answered: private chats can be turned off per member role (Member roles → "Private chats"); that blocks chat requests
  but people search still works (it also serves inviting people to rooms). No site-wide switch.

## 2026-12-03 — No people search for roles without private chats

- Owner asked: members whose role has "Private chats" off can't search people; room admins can still find people to
  invite to their rooms.
- Server (`people` in service.ts): such a member gets no results unless the search comes with a room they are an admin
  of (`room`, sent by the room sheet's invite search). The team and other roles unchanged.
- Chat (chatBackend.ts, `canFindPeople()`): the search box doesn't look people up and reads "Search rooms"
  (`chat.searchRooms`, en + fr); the person card (still reachable from the "online now" row) says "Your role can't start
  private chats." instead of offering a request that would fail.
- Checked on the throwaway DB with a role without private chats: plain search → nothing, invite search in their own
  room → results, chat request refused; placeholder and empty people section in the browser; a normal member unchanged.

## 2026-12-07 — Chat reference for the mobile app (`docs/CHAT-MOBILE-API.md`)

- New doc: every chat function for building the mobile app's screens — all 49 API actions, the live stream and its 16
  event types, data shapes, conversation ids (stored vs app names), permissions, rules, limits, files, web-only
  features to rebuild, a screen-by-screen map, back-office settings that affect the app, and product ideas.
- Checked twice against the code (actions / events / fields cross-checked by script).
- Found 3 backend gaps for a native app (documented in §2, nothing changed in code yet):
  1. login / signup / reset return the session token only as a cookie; in production Payload ignores that cookie from
     a native app (CSRF check), so the app needs the token in the JSON and an `Authorization: JWT` header;
  2. no `GET /chat-api/config` (texts, rules, limits, stickers, wallpapers are only rendered into the web page);
  3. notifications are Web Push only (native apps need APNs / FCM / Expo Push).

## 2026-12-08 — Mobile screens list (`docs/CHAT-MOBILE-SCREENS.md`)

- New doc: all 55 screens the chat mobile app needs, with names (A1…I8), what each does, who sees it, what's on it,
  where it leads, its states and the API calls behind it; navigation map, at-a-glance table and a suggested build order.
  Sections: start & account, chat list, conversation, people, groups & channels, me & settings, shared pieces, team,
  proposed new screens (marked New).
- Same content published as a shared doc ("OddsClub Chat — mobile app screens") for the app team.
- No code changed. The 3 backend gaps from 2026-12-07 still block a native build (noted under Build order).

## 2026-12-12 — Server ready for the mobile app (the 3 gaps of CHAT-MOBILE-API.md §2)

- **Token sign-in.** `login` / `signup` / `reset` answer `{ name, token, exp }` when the request has `x-oc-client: app`
  (the website still gets only the cookie). New action `refresh` (Payload `refreshOperation`: same session, new token,
  30 days). `logout` now also ends the session on the server (Payload `logoutOperation`), for the app and the website,
  so a copied token / cookie stops working. Forwarding a picture now passes the app's `Authorization` header as well as
  the cookie (`ctx.auth` replaces `ctx.cookie`).
- **`GET /chat-api/config?locale=xx`** (`src/app/chat-api/config/route.ts`): public, cached 60 s — all strings, chat
  settings + house rules, stickers, wallpapers, matches, languages, the OddsClub theme's values (`loadSite` now also returns
  `chatTheme`), and `push: { web, native }`.
- **Native push** (`src/chat/push-native.ts`, Node built-ins only, nothing to install): Expo (`EXPO_ACCESS_TOKEN` or
  `EXPO_PUSH=on`), FCM HTTP v1 (`FCM_SERVICE_ACCOUNT`), APNs over HTTP/2 (`APNS_KEY`, `APNS_KEY_ID`, `APNS_TEAM_ID`,
  `APNS_BUNDLE_ID`, `APNS_PRODUCTION`). `push-subscriptions` gained `channel` (web / expo / fcm / apns), `token`,
  `platform`; `p256dh` / `auth` no longer required; a phone's `endpoint` is `<channel>:<token>` (still one row per
  device, unique). `push.ts` sends each row through its channel; who is notified and the text are unchanged. Phones the
  service reports gone are forgotten; Apple's `BadDeviceToken` is kept (usually a sandbox / production mix-up).
  `push-subscribe` / `push-unsubscribe` accept `{ native: { kind, token, platform } }`. New string `push.err.device`
  (en + fr). `payload-types.ts` edited by hand for the new fields.
- **Checked** on a local throwaway database (`oc_mobile_test_tmp`, dropped afterwards), dev server with
  `NEXT_PUBLIC_SERVER_URL` set as in production: app sign-up returns the token; website login doesn't; the token works on
  actions and the stream; the cookie alone without the site's Origin is refused (the original problem); `refresh`;
  phone registration (one row per phone, updated in place; bad token and unset service refused); app logout kills the
  token while the website session stays; website login / logout unchanged and its old cookie is refused after logout.
  The three senders tested against fake Expo / Google / Apple services (16 checks: JWT signatures verified with the
  public keys, URLs and headers, "gone" handling, Google token reused). **Not** tested against the real Expo / Firebase /
  Apple services (needs the app's real keys and a phone).
- Docs: CHAT-MOBILE-API.md §2, §3 (+ new §3.1 config), §8.1, §8.7, §13, §16; CHAT-MOBILE-SCREENS.md; NOTIFICATIONS.md
  (Mobile app section); `.env.example`.

## 2026-12-12 — Backend split into its own program (API) + Swagger for the mobile team

**What changed** (branch `split-api`, not committed):
- The repository is now a **pnpm workspace**: `apps/api` (`@oddsclub/api`: Payload, MongoDB, chat, matches, back
  office `/admin`, `/cms`, files, share images), `apps/web` (`@oddsclub/web`: the public website, **no database**) and
  `packages/shared` (types and helpers both use). One API serves the website, the back office and the mobile app.
- New on the API: `GET /site-api/{site,languages,brand,room-card}`, the read-only data the website shows
  (`src/lib/site-data.ts`). The website fetches it over HTTP (`apps/web/src/web/api.ts`, `API_URL`).
- The website forwards `/chat-api`, `/match-api`, `/api`, `/brand`, `/favicon.ico` to the API (`src/web/forward.ts`;
  streams bodies, the SSE feed, cookies). Browsers keep one address, so the sign-in cookie and the chat code are
  unchanged. Nginx sends these paths straight to the API (saves a hop).
- Payload: `serverURL` is `''` (file URLs relative), `csrf` = the origins of `NEXT_PUBLIC_SERVER_URL` (API) and
  `SITE_URL` (website). Uploads accept the forwarded host. New env var **`SITE_URL`** (API + website); the API's
  **`NEXT_PUBLIC_SERVER_URL` is now the API's address** (`https://api.<domain>`).
- Back office links and the chat-theme preview point to `SITE_URL` (`backoffice/lib/site-url.tsx`); the preview's
  `postMessage` is origin-checked both ways (`cfg.adminOrigin`).
- **Swagger for the mobile developers:** `https://api.<domain>/docs` (UI) and `/docs/openapi.json`, built from
  `src/api-docs/openapi.ts` (56 operations: every chat action, uploads, stream, config, matches). Sign in from the page
  with `x-oc-client: app`, *Authorize* with the token, call anything. `API_DOCS=off` hides it.
- Deploy: two systemd services (`oddsclub-api` :3001, `oddsclub-web` :3000) replace `oddsclub`; `deploy.sh` switches
  over and can roll back to a pre-split release; Nginx gets an `api.` server block; Dockerfile has targets `api` and
  `web`; `docker-compose.yml` runs mongo + api + web.
- Docs updated: DEPLOYMENT, VPS-SETUP (incl. "Moving a server that ran the old single service"), ARCHITECTURE §1/§8,
  HANDOFF (layout, commands), CLAUDE.md (type-check), CHAT-MOBILE-API §3 (base URL, Swagger, file URLs).

**Checked:** type-check of api, web, shared; the website imports no Payload code (import-graph script); both programs
run side by side on a throwaway database: every page 200 through the website, cookie sign-in/out, the live stream
through the forwarder, picture upload (and refused from another origin), private picture with/without the cookie,
`/admin`, `/docs` (sign-up + Authorize + calls in the browser), theme preview across origins; `nginx -t`; `bash -n` on
the scripts. **Not checked:** `pnpm install` / `pnpm build` in the new layout, the Docker images.

**Owner must:**
1. `pnpm install` at the root (rewrites `pnpm-lock.yaml` for the workspace).
2. Create `apps/api/.env` from your current root `.env`, then set `NEXT_PUBLIC_SERVER_URL=http://localhost:3001` and
   add `SITE_URL=http://localhost:3000`. Create `apps/web/.env` from `apps/web/.env.example`. (The root `.env` can then go.)
3. `pnpm dev` (both), open http://localhost:3000/en and http://localhost:3001/admin and http://localhost:3001/docs.
4. `pnpm build` once to confirm the production build.
5. Optional cleanup at the root: `.next/`, `tsconfig.tsbuildinfo`, `next-env.d.ts`, `AGENTS.md`.
6. Production: DNS `api` record, certificate for `*.domain`, the two env changes, then the steps in VPS-SETUP
   "Moving a server that ran the old single service".

### 2026-12-13 — mobile app design downloaded (Flutter)
- Owner decision: the mobile app is **Flutter**, not Expo. Recorded in `docs/HANDOFF.md` §2 and `CLAUDE.md`; Flutter notes
  added to `docs/CHAT-MOBILE-API.md` §7 and `docs/NOTIFICATIONS.md`.
- Downloaded the whole design artifact "OddsClub Chat mobile screens" (427 files, every sha256 checked) into
  `design/mobile/screens/`, **one folder per canvas page / theme**: `1-v1-original` (182), `2-v2-flat` (20 palette
  boards + colours), `3-glass`, `4-clay`, `5-soft`, `6-bold`, `7-aurora` (7 boards + colours each),
  `8-v2-single-screens` (182, the build source, codes A1–N2). Links between folders were rewritten.
- Added `design/mobile/tokens.json` (17 tokens, 13 palettes = 8 app themes + night twins + 5 board palettes, 6 styles,
  fonts, motion), `styles.css`, `generate-index.py` → `SCREENS-INDEX.md`, `NAVIGATION.md`, `SCREEN-TEXT.md`.
- Wrote **`docs/MOBILE-APP-DESIGN.md`**, the guide for any agent: how to view the files, file anatomy, design system with
  Flutter names, screen catalogue, design ↔ API coverage (what the backend lacks: edit, pin, translate, mentions,
  stories, calls, radio, watch, delete account), Flutter mapping, build-order proposal, rules, open questions.
- Nothing built yet: **the Flutter app waits for the owner's start instructions.** Nothing committed.
- Completeness check: all 425 design files are whole HTML pages (start, end, balanced tags and scripts), and every
  palette row on every board has the same screens. The 5 non-Flat styles show a 21-screen sample by design; noted in
  `docs/MOBILE-APP-DESIGN.md` §4.3.
- Owner: use the **foundations-first-architecture** skill. `docs/MOBILE-APP-DESIGN.md` updated: §0 decision; new §7
  (7.1 inventory of what to reuse: tokens.json, styles.css, group G screens, `packages/shared/gradient.ts`, config,
  OpenAPI spec, stream; 7.2 foundation layer in order with folders and "done when" checks; 7.3 API foundation still
  missing: typed schemas, error codes per action, test accounts + fake providers, Postman/Bruno export, CI breaking-change
  check, Dart client generated from the spec; 7.4 Flutter mapping); §8 build order now starts with step 0 "Shared
  foundation" and each step names the foundation pieces it uses; §9 anti-duplication rules and the finish checklist;
  §10 questions on state management (Stacked MVVM named by the skill) and when to do 7.3. `CLAUDE.md` points to it.
- Owner: the app framework is **Stacked** (MVVM). Guide §0 decision; §7.2 rewritten to the Stacked layout (`app/app.dart`
  registers routes, services, dialogs, sheets; generated locator/router; foundation = services, models, utils,
  ui/common, ui/widgets/common, dialogs, bottom_sheets; features = ui/views View + ViewModel) and Stacked rules (which
  ViewModel base class, services via locator, navigation/dialogs/toasts only through stacked_services, test helpers).


### 2026-12-13 — API foundation done, mobile app started (Flutter + Stacked)
- **API foundation (guide §7.3), all six pieces:** typed schemas for every action and stream event
  (`apps/api/src/api-docs/schemas.ts`), errors per action read from the service code (`gen/errors.ts` →
  `errors.gen.ts`, 48 actions), Postman collection, breaking-change check, Dart client generator (`gen/dart.ts`),
  `pnpm api:docs` / `pnpm api:check`, CI `.github/workflows/ci.yml` (api: typecheck + api:check; mobile: generated files
  current, analyze, test). Outputs in `docs/api/`.
- Live checks against a throwaway database found three spec mistakes, fixed: `hello.threads` / `reports` only for team
  viewers; `history.before` required; team accounts sign in with `/api/users/login` (documented as `teamLogin`).
- Test data: `pnpm seed:test` (refuses in production) and the `test` push channel (`PUSH_TEST=on`, `/docs/test-push`;
  `push-subscriptions.channel` gains `test`, `payload-types.ts` edited to match).
- **apps/mobile** created (`flutter create`, org `com.oddsclub`): Stacked app (`lib/app/app.dart`), services (storage,
  logger, API over `OcHttpTransport`, session, config with offline copy, theme, live stream with reconnect / presence /
  background close), utils, constants, `OcError`, theme layer (12 palettes generated from tokens.json, the 6 styles'
  surfaces incl. inset shadows, blur, aurora background), shared widgets (button, icon button, link, text / search
  field, chip + filter tabs, avatar with ring and dot, badge, live dot, list row, section title, switch, header, dock,
  skeleton, empty / error states, bubble), confirm dialog, options sheet, startup view, Foundations gallery.
- Tests: 31 (utils, SSE, transport, every captured answer round-trips through the generated models, every widget builds
  in every theme × style, dock / field / switch behaviour). `flutter analyze` clean. Ran on the iOS simulator against
  the local API: startup → config → stream live → gallery. Fixed from that run: the flat dock is frosted with a line,
  flat cards have their 1 px line, the dock badge flips colour on the picked item.
- Generator fix: required keys that are null (`reply`, `agent`, `uid`) are now written back by `toJson`.
- Not done: push service (needs Firebase / Apple settings), `OcSegmented`, `OcToast` (with their first screens).
- Owner to do: `pnpm install` (lockfile, so CI's `--frozen-lockfile` passes); put the Sofia Sans / Sofia Sans Extra
  Condensed .ttf files in `apps/mobile/assets/google_fonts/` (else google_fonts downloads them once); confirm the app id
  `com.oddsclub.oddsclub` before the stores. Nothing committed.

### 2026-12-13 (later) — start and account screens (A1–A9)
- **Screens** (Stacked View + ViewModel each): A1 splash, A2 / A2n unavailable / offline, A3 welcome (language picker
  from the config's languages, drawn match picture), A4 / A4e sign in, A5 / A5e create account (avatar colours with
  shuffle, 18+ and house rules box), A6 forgot password, A7 / A7d / A7x reset status (polls every 20 s, approved → A8),
  A8 new password (checklist), A9 house rules (from Chat settings, read or accept). Design differences forced by the
  API are listed in `docs/MOBILE-APP-DESIGN.md` §8 step 1.
- **Shared layer first** (used by these screens, reusable everywhere): text field redrawn to the design (label inside,
  2 px red ring + message on error, help line), back chevron, page frame `OcPage`, screen title, notice banner, status
  icon (with waiting rings), round checkbox (error under its label), check rows, info card, logo mark, styled server
  text (`**bold**`, `__em__`), progress bar, toasts (`ToastService`, G2 look, tap to close), flat background now the
  design's wash → ground gradient. `StartService` (where to go at start / after sign-in), `OcFormModel` (form view
  models; server errors go under the field whose text they match), pending reset kept in secure storage
  (`SessionService.askReset / resetStatus / finishReset / dropReset / acceptRules`), `ConfigService.useKept()`.
- **Server texts**: new `app.*` group (18 keys, en + fr) in `apps/api/src/i18n/strings.ts`; seeded automatically.
- **Bug fixed** (found by the end-to-end run): restarting the live stream (every sign-in) threw "Connection closed" and
  an old connection could tear down the new one; connections now carry a number and old ones are ignored. Unit test added.
- **Tests**: 51 (flow tests for start, sign-in incl. team fallback and locked, sign-up incl. server "name taken",
  forgot / status / new password; every A screen built in every style, light and night). End-to-end test
  (`integration_test/`) passed on the iOS simulator against the local API with the test accounts.
- Owner: the fonts still download at first start; a failed download shows as an error in logs. Bundling the
  Sofia Sans .ttf files (owner step from the previous entry) removes that. Nothing committed.

### 2026-12-13 (later) — chat list (B1–B4, B6) and search (B2)
- **Shared data layer**: `ChatService` builds everything the chat shows from the stream (`hello`, then `msg`,
  `peersDelta`, `pm`, `groups` → `groups` call, `matches`, `receipt`, `profiles`, `thread`, `agent`, `access`), with the
  website's rules (API §12): stored → app room ids, room order (help chat, lounge, live matches, newest), preview line
  (typing · latest reaction · group states · waiting · match event · last message · hints), unread from the last seen
  message per room (kept on the phone; match events don't count), ticks from receipts, online / typing / "here" from
  peers, names asked from `profiles` when unknown. The last `hello` is kept on the phone (deleted on sign-out) so the
  list shows offline. Model `lib/models/chat_room.dart`.
- **Screens**: chat list (header, tabs, rows, match cards, online strip, requests card, guest card, offline banner,
  pull to refresh, dock), requests sheet, row actions (mark read, mute / unmute a group via `push-prefs`, leave with
  confirm), search. Home is now the chat list (the design gallery moved to the account sheet, developers only).
- **Shared widgets**: `OcChatRow` (+ tags, ticks, highlighted search letters), `OcMatchCard` + `OcCrest`,
  `OcPeopleStrip`, `OcBanner`; dock label sized to the dock's width.
- **Server texts**: 31 more `app.*` keys (tabs, dock, search, offline, requests), en + fr.
- **Bugs found and fixed** by the end-to-end runs: a sign-in the server no longer accepts (expired, revoked) left the app
  showing a guest list as if signed in — now `SessionService.ended(byServer: true)` (guest `hello` while signed in, or a
  401) returns to the start with "You're signed out"; the requests sheet stayed open empty when the server's answer came
  after the call; chat titles were cut at half width; the account button read two labels to screen readers.
- **Tests**: 68 (ChatService against the captured `hello` answers: ids, order, previews, unread, messages replace /
  delete, typing and online, requests, matches tabs and badge, reactions, guest and team, kept list, ended sign-in;
  view models; every B screen in every style, light and night). End to end on the iOS simulator against the local API
  (`integration_test/chat_list_test.dart`): Ana signs in, Cleo's request appears live and is accepted, Ben's message
  moves his chat up, mark as read, search, nothing found, empty Matches tab — passes; the account test still passes.
  `test/fixtures/config_en.json` recaptured from the clean dev database (new texts). Nothing committed.

### 2026-12-13 (later) — conversation (C1–C4, C9–C11, C13, C14)
- Owner confirmed: **build from the V2 designs** (not V1).
- **ChatService** gains the conversation: send with a pending bubble replaced by the server's copy (clientId), failed
  messages with Retry / Remove, reactions (shown at once, one per person), delete, report, forward (≤ 5), older
  messages (`history`, 40 a page), delivered / read receipts (batched), slow mode, the message rules
  (`lib/utils/message_rules.dart`, same order as the website; promo codes left to the server), the composer gates.
- **Screens**: conversation (`ConversationView` for every chat kind), message menu, forward sheet, picture viewer,
  message info. Opening a chat from the list and from search now works.
- **Shared widgets**: bubble rebuilt (author, forwarded, quote, media, ticks, reactions, failed), message parts (ticks,
  day chip, system note, new divider, event row, typing row, reply quote, reactions, photo / voice / locked views),
  composer, reply bar, gate card, match header, message menu.
- **Server texts**: 13 more `app.*` keys (en + fr).
- **Fixed on the way**: the message menu had no Material base (debug underlines on its texts); a broken thumbnail
  image raised errors; the menu's "Forward" read "Forwarded".
- **Tests**: 84 (message rules; sending, targets, failure and retry, reactions, history, receipts, gates, slow mode;
  conversation items, menu actions, subtitle, rule check; every message kind drawn in every style, light and night;
  the menu opens again after a reaction). End to end on the iOS simulator (`integration_test/conversation_test.dart`):
  send, Ben's live reply, react, reply, forward to the lounge, delete with confirm, the forwarded copy in the lounge —
  passes; the chat list and account tests still pass. Test-harness notes: the end-to-end tests let the app's own pointer
  cancels through (`shouldPropagateDevicePointerEvents`) and long-press with a real-time hold.
- **Owner to add** (pnpm can't do it; `flutter pub add` in apps/mobile): an image picker (photos, C6), an audio
  recorder and player (voice, C5), and saving to the gallery. Nothing committed.

### 2026-12-14 — people (D1–D3)
- **ChatService**: `relationOf(person)` decides the person card's state in one place (D1 table); `requestChat` (a
  person who takes anyone: the chat opens at once; else waiting), `respond` now updates the relation at once
  (the stream confirms), `sentRequests`, `blockedPeople`.
- **Screens**: person card (D1), send-request sheet with a checked note (D2), requests screen Received · Sent (D3,
  replaces the earlier requests sheet), blocked people (D3b). Entry points: search, the online strip, the chat header
  (one-to-one) and avatars in shared rooms, the requests card, the account menu.
- **Shared widget**: `OcSegmented` (two / three choices).
- **Server texts**: 22 more `app.*` keys (en + fr).
- **seed:test** now also deletes the test accounts' "forgot password" requests (the 3-a-day limit broke repeated
  test runs).
- **Tests**: 88 (every relation, asking open / ask-first, card lines and tags, unblock, requests screen answering,
  every D screen in every style, light and night). End to end (`integration_test/people_test.dart`): find Cleo, send
  a request with a note, withdraw it, Cleo's request arrives live, accept on D3, block Ben from his chat header
  (confirm), unblock — passes; the chat list, conversation and account tests pass too.
- Leftover: `apps/mobile/lib/ui/bottom_sheets/requests/` (the old requests sheet) is no longer used; deleting it was
  not allowed in this session — the owner can delete it. Nothing committed.

### 2026-12-14 (later) — groups & channels (E1–E9)
- **RoomService** (new, shared): room info, join with answers, change answers, create, save (every field), colours,
  members, invite / accept / decline / remove / co-admin, people to invite, invite link (peek / get / reset / off),
  join by link, archive / delete. Each change refreshes the group list.
- **Screens**: group info, join questions, one create / settings form, members (three tabs), invite people, invite link,
  join by link (+ broken link), archive / delete. Entry points: "+ New" on the chat list (roles that may create), a
  group chat's header, the composer gates (Join / Ask / Answer open the questions).
- **Shared widgets**: `OcChoiceCard`, `OcSwitchRow`.
- **Server**: config sends `siteUrl` (from SITE_URL) so the app can build invite links (description + Dart client
  regenerated); a group's `answered` is now true for its admins and owner (they never have to answer — the server
  already let them post, the flag said otherwise).
- **App fixes found by the end-to-end run**: the new group's owner saw "Answer the questions to post" (the gate now
  follows `canPost` first); member lists showed "You" as my name; group info had two "Manage" buttons going to
  different screens (the action one is now "Settings").
- **Server texts**: 44 more `app.*` keys (en + fr).
- **Tests**: 94 (create checks and payload, settings send every field + colours, required answers, admin without
  answers can write, delete needs the name, every E screen in every style, light and night). End to end
  (`integration_test/groups_test.dart`): create with a question, info, invite link on the site address, Ben asks with
  his answer, accept, co-admin, delete with the name — passes; the other four end-to-end tests pass too. Test helpers
  now scroll long screens to what they tap and target the screen's own list. Nothing committed.

### 2026-12-14 (later) — account & settings (F1–F9)
- **Theme layer**: `OcChatLook` (bubble shape, text size, wallpaper, dim at night, font) carried by the app theme;
  `ThemeService.setLook` keeps it on the phone. Bubbles take their corners and text style from it; conversations draw
  the wallpaper (`OcWallpaperView`, drawn patterns). The gallery's theme card became the shared `OcThemePreview`.
- **ChatService**: my private-chat policy (`pm-policy`), lock-screen text (`push-prefs {preview}`), saving my profile
  (name / colours / remove photo, shown at once).
- **Screens** (V2 designs): account, edit profile, who can message me, notifications, appearance (one screen, 4 steps),
  language. Members open Account from the avatar; guests keep a short sheet (sign up / in, language).
- **Server texts**: 55 more `app.*` keys (en + fr).
- **Bugs found by the end-to-end run**: Next in the appearance steps did nothing (Stacked refuses to open the same
  screen twice unless told); the theme cards read the button name plus the preview's texts to screen readers; the
  theme preview card overflowed at small sizes.
- **Tests**: 98 (look round-trip and storage, policy / lock text / profile calls, a refused name, every F screen in
  every style, light and night). End to end (`integration_test/settings_test.dart`): rename, policy, lock text,
  theme + style + bubbles + wallpaper + font then the new look in a chat, French and back — passes; all five other
  end-to-end tests pass. Nothing committed.

### 2026-12-14 (later) — team screens (H1, H2)
- **ChatService**: report counts (`hello.reports`, `reports` events), help chats waiting for an answer, `loadThread`
  (the `thread` call, once), `muteMember` / `isMuted` (the `mute` call; `mod` events).
- **Screens**: team inbox (Waiting · All) with a button and waiting count on the team's chat list; a member's help chat
  loads when opened, shows the member's last seen and "Reply as …"; messages carry "Reported by N" for the team; the
  message menu adds Mute / Unmute (team) and Remove from room (group admins).
- **Fix**: an icon button's badge was read to screen readers as part of its name; badges are now drawn only and the
  inbox button says "Team inbox, 1 waiting".
- **Server texts**: 9 more `app.*` keys (en + fr).
- Note: team sign-ins (back-office accounts) last 2 hours (Payload `users` setting), members' 30 days.
- **Tests**: 101 (waiting help chats, loading a thread once, mute / unmute, report counts, the team's menu, team screens
  in every style). End to end (`integration_test/team_test.dart`): the team signs in on the member screen, answers Ana's
  help chat from the inbox, sees the reported lounge message, mutes and unmutes Ana — passes; all six other end-to-end
  tests pass. Nothing committed.

### 2026-12-14 (later) — match stats (C12)
- **Shared layer**: `OcMatchDetails` (the match's `details` from `match-api/detail`, read leniently: statistics,
  line-ups with rows from the formation, events without shoot-out kicks, HT / ET / pens), `MatchService` (the call,
  kept a minute per match), `ChatService.matchStatus` (the minute / FT / kick-off, before written twice), widgets
  `OcTabBar`, `OcStatRow`, `OcPitch`, `OcTimelineRow`, `OcOddCell`, `OcFormat.odd`; the match header can be tapped.
- **Screen** (V2 designs): opened from the match room's header; score, HT, stadium and referee; tabs only for what the
  match has: Statistics, Line-ups (pitch, coach, substitutes), Timeline (newest first, half-time), Odds before kick-off
  (the outcome that came true marked); "Open the match chat" when not opened from the room. Not built: "Both teams to
  score" and the live "Now" row (no such data).
- **Server texts**: 10 more `app.*` keys (en + fr). The existing `pe.draw` reads "Dessiner" in French (to draw a picture),
  so the odds use their own `app.oddDraw` (Nul).
- **Fix**: four tabs did not fit a 390 pt phone (the last one was pushed off screen); the tabs now share the width.
- **Tests**: 109 (the details, the tabs, timeline, odds, error and retry, the one-minute keep, every tab in every style,
  light and night). End to end (`integration_test/match_stats_test.dart`, needs a match on the board with details —
  the dev server has no football key, so they were put on a made-up local test match): room header → stats, line-ups,
  timeline, odds → back — passes. The chat list test no longer assumes the Matches tab is empty; all eight
  end-to-end tests pass. Nothing committed.

### 2026-12-14 (later) — take a break (I7) and spoiler shield (J3)
- **Shared layer**: `BreakService` (the break's end kept on the phone; while it lasts the live stream stays closed:
  nobody sees me online, messages wait on the server; ends by itself, also across restarts, and on sign-out),
  ChatService spoiler shield (rooms kept on the phone, what counts as a spoiler, tap to see), `OcSpoilerPill`,
  `OcNotice` can take its own icon, `OcFormat.until`, storage keys `oc.chat.shield` / `oc.break.until`.
- **Screens** (V2 designs): I7 Take a break from Account (1 hour, Tonight until 08:00, 24 h, 7 / 30 days); the chat
  list on a break (card with "End break now", chats "Paused" and closed, no online strip, no offline banner); odds
  hidden on the match stats. J3 shield button in the header of the lounge, match rooms and groups: goal / card rows and
  others' messages with a score ("2-1", "3:0", not a time like "20:30") or a goal word (`app.spoilerWords`, en + fr)
  become "Tap to see score"; the match header hides the score; the chat list preview says it is hidden.
- **Fix**: rooms whose header opens nothing (lounge, match rooms) showed it faded and read it as a disabled button.
- **Server texts**: 27 more `app.*` keys (en + fr).
- Not built: "Still tell me final scores" (needs push), bet slips (none in the app), J13 (no design). J6 permission
  screens, J11 data and storage and J12 update required wait for packages (see the design doc, step 5).
- **Tests**: 117 (break lengths, start / end / kept / expired, the list on a break, sign-out ends it, what counts as a
  spoiler, shield per room, reveal, the screens in every style). End to end (`integration_test/break_shield_test.dart`):
  shield in the lounge with Ben's score blurred then revealed; an hour's break from Account, the stream closed, a
  message from Ben waits, "End break now" brings it — passes. All nine end-to-end tests pass. Nothing committed.

### 2026-12-14 (later) — no bottom sheets in the conversation (owner's request)
- The owner asked for the usual chat-app patterns instead of sheets in the conversation. C10 Forward is now a full page
  (`views/forward`: what is forwarded, search, chats with a tick, "Send (n)" bar; back to the chat once sent).
  "Didn't send · Tap to retry" opens the same menu as a long-press, next to the message (Retry / Delete). Delete
  confirmations stay a centered dialog; "Delete for everyone / for me" (drawn as a sheet) will be that dialog; Attach
  will be a pop-up above the + button. The conversation no longer uses `BottomSheetService`.
- The old `bottom_sheets/forward/` files are unused (kept until the owner agrees to delete them, like `requests/`).
- Still sheets outside the conversation: chat-list row actions, the guest menu, member actions — asked the owner.
- **Tests**: 119 (the forward page, retry / discard from the menu). End to end: `conversation_test` forwards through
  the page — passes. Nothing committed.

### 2026-12-14 (later) — pop-up menus everywhere; edit message, pin / archive, delete account
- **No more option sheets** (owner): `showOcMenu` (the message menu, widened: an optional lifted preview, title,
  description, a hint per action) and `MenuService` (view models open it; tests use `FakeMenus`). Used by chat rows
  (the row lifts), the guest account button, room members, the language picker, the dev gallery. `OcOption` merged
  into `OcMenuAction`. Room avatars now come from `ChatService.roomPicture` (the list and the conversation each had
  their own copy). Unused, to delete by the owner (auto mode refused): `bottom_sheets/forward`, `requests`, `options`.
- **Server**: `edit` (own messages, 48 h, the send rules; `editedAt`, wire `edited`), `chat-prefs` (pins ≤ 5 and
  archive on the member, in `hello.me`), `delete-account` ("DELETE"), members' `beforeDelete` clean-up
  (`src/chat/forget.ts`: rooms pass on, requests / push / stickers / receipts / resets / photo go, messages stay).
  Texts in en + fr; Swagger, Postman and the Dart client regenerated; Payload types regenerated.
- **App**: Edit in the message menu (the composer takes the text, a pencil bar, Send saves, "edited 12:15");
  Pin / Archive in the row menu, a pin on pinned rows (the unread badge wins), "Archived (n)" row and the Archived
  page; Account → Delete account (J5 design: what goes, a break instead, type DELETE); authors without a profile
  show "Deleted account".
- **Tests**: 129. End to end (`integration_test/edit_pin_delete_test.dart`): edit a lounge message, pin Ben, archive
  and restore the lounge, a throwaway account deletes itself and can't sign in again — passes. Two hangs on the
  simulator came from overlapping runs; runs now have a 15-minute limit. Nothing committed.
- **Last sheet gone**: D2 send a chat request is now a centered dialog (`dialogs/send_request`, Send / Cancel); the app
  no longer registers or uses `BottomSheetService`. Unused leftovers for the owner to delete: `lib/app/app.bottomsheets.dart`
  and `lib/ui/bottom_sheets/` (forward, options, requests, send_request). All ten end-to-end tests pass; 129 tests.

### 2026-12-14 (later) — report with a reason (J4), mentions (I8)
- **Server**: `report` takes `reason` (selling · abuse · spam · scam · promo · other; "selling" added to the reports'
  choices) and a `note` (≤ 140); Swagger / Postman / Dart client and Payload types regenerated.
- **App**: Report is a page (no sheet) with the message and four reasons, then "Thanks, we've got it" with Also block
  (members) and Hide their messages in this room (`ChatService.hideAuthor`, kept on the phone). "@" in shared rooms
  offers up to 5 people (who wrote here, newest first, then who is here now) above the composer; picking writes
  "@Name "; bubbles show "@Name" in bold. `ChatService.hereIds`.
- **Fix found by the end-to-end run**: a switch row only flipped on the switch; the whole row flips it now (every
  switch in the app).
- 30 more `app.*` texts (en + fr). **Tests**: 133. End to end (`integration_test/report_mention_test.dart`): Ben's
  ticket sale reported as spam, Ben hidden in the lounge then shown again, "@Be" → Ben — passes. Nothing committed.

### 2026-12-14 (later) — travel through the match (J13), goal moment, while you were away (J2); deploy check
- Owner: stop the slow simulator runs, finish the screens and get the separated API online. Simulator runs stopped
  (they kept freezing after keyboard screens; restarting the simulator did not cure it); checks are the analyzer,
  unit / widget tests, typecheck and `api:check`.
- **Production builds pass**: `pnpm build:api` and `pnpm build:web` both build. To go online the split must be
  committed and pushed (the VPS deploy pulls a branch), and the server set up (`docs/DEPLOYMENT.md`).
- **Shared**: `OcMatchClock` (utils/match_clock.dart), `OcMinuteBar`, `OcGoalMoment`, `ChatService.goals` (live goal
  rows), `ChatService.awayAt` / `catchUpMatches` / `catchUpChats` (app lifecycle, `oc.chat.away`).
- **Screens**: match room history button → minute bar, list from that minute; goal moment over the room; chat list
  "While you were away" card → CatchUpView (Jump to 58' opens the room read back from the goal).
- 16 more `app.*` texts (en + fr). **Tests**: 138. Nothing committed.

### 2026-12-14 (later) — deploy guide
- `docs/DEPLOY-STEP-BY-STEP.md`: the owner's checklist to put the split API + website on the VPS (upgrading the old
  single service, or a new server via VPS-SETUP), with checks, rollback and a table of failures.
- Found: `pnpm-lock.yaml` is out of date with the split's `package.json` files (`--frozen-lockfile` fails), so a deploy
  would stop at "Packages". The owner runs `pnpm install` and commits the lockfile (step 1.1). Both production builds
  pass (`pnpm build:api`, `pnpm build:web`). Nothing committed.

### 2026-12-14 (later) — production API in the app; search in a chat (J8), saved messages (I5), folders (I6)
- The app calls `https://api.avitburundi.com` unless `OC_API_BASE` says otherwise (`local` = this computer).
- **Server**: `chat-folders` (member `chatFolders`, ≤ 10 folders, ≤ 24-character names, in `hello.me.folders`);
  docs, Dart client and Payload types regenerated. `packages/shared/brand.ts` declares `process` itself (the owner's
  `pnpm install` stopped hoisting Node's types to it; typecheck failed there).
- **App**: search in a chat; Save / Remove from saved (`ChatService.saved`, `oc.chat.saved`) and the Saved page;
  folders (`ChatService.folders`, folder tabs, Move to folder, `NameDialog` for new / rename). Test helpers:
  `FakeDialogs`; every `app.*` text is now in the test configuration (244 were missing).
- **Tests**: 145. The owner committed and pushed `split-api` (8f126bc); these changes come after it. Nothing committed.

### 2026-12-14 (later) — predictions (I2) and my teams (J1)
- **Server**: collection `predictions` (match, member, pick, result, points; key match|member), `src/chat/predictions.ts`
  (`predict` until kick-off, `predictions` for a match and/or me; settled lazily once a match is FT); `src/chat/teams.ts`
  (`teams` from the last 2000 matches with logos, cached 10 min; `my-teams` on `members.teams`, in `hello.me.teams`);
  members' delete hook removes their predictions. Docs, Dart client and Payload types regenerated; API production
  build passes. New collection: no migration (MongoDB).
- **App**: `OcPredictionCard`; poll in match rooms; My predictions; Who do you follow; my teams' matches first.
- Packages for photos / voice / permissions / storage / update: one `flutter pub add` command given to the owner.
- **Tests**: 148. Nothing committed (push before the next deploy).

### 2026-12-14 (later) — photos, voice, save, permissions, update required, data and storage
- The owner added image_picker, record, just_audio, permission_handler, path_provider, connectivity_plus,
  package_info_plus, url_launcher, gal, app_links.
- **Platform**: Android release manifest had no INTERNET permission (a store build couldn't reach the API): added with
  ACCESS_NETWORK_STATE, RECORD_AUDIO, WRITE_EXTERNAL_STORAGE (≤ 28), POST_NOTIFICATIONS. iOS: camera, microphone,
  photos and photos-add usage texts; permission_handler switches in the Podfile (CocoaPods runs again on the next build).
- **Shared**: MediaService (pick, record with levels → 64 peaks, one player, save to gallery), PermissionService +
  PermissionFlow, DataService, `compareVersions`; ChatService sends photos and voice through the same pending / failed /
  retry queue as text. Composer: mic + OcRecordingBar. OcVoiceView play / pause, OcPhotoView local preview and tap to load.
- **Server**: Chat settings → Mobile app (minimum version, store pages) in `config.app`.
- **Screens**: attach menu, recording, playback, Save to phone, J6 permission pages, J12 update required, J11 data and
  storage. Fixed on the way: the data page overflowed on narrow screens.
- **Tests**: 157 (fakes for media, permissions, data and dialogs). Nothing committed.

### 2026-12-14 (later) — photo editor, crop, stickers, albums (C7, C7c, C8)
- **Shared**: `models/photo_edit.dart` (strokes, texts, stickers placed in 0–1 units; the crop and quarter turns),
  `OcPhotoCanvas` (the picture cropped and turned + the layers; the same widget on screen and when saved), `OcColorDots`;
  MediaService `pickPhotos` (≤ 10), `photoOf`, my stickers (`stickers`, `sticker`, `sticker-remove`); ChatService
  `sendAlbum` (one `batch`, the caption on the first; one failing doesn't stop the others).
- **Screens**: PhotoEditorView (crop · text · stickers · draw, caption, Send: RepaintBoundary at the photo's size),
  PhotoCropView (frame with corners, aspect choices, turns). Attach: one photo → editor; several → album.
- **Tests**: 161 (fake navigation now gives screens' results back). Nothing committed.

### 2026-12-14 (later) — stickers as messages (C8)
- **Server**: message field `sticker` (wire `sticker`), action `sticker-send` (only an active team sticker or one of
  the sender's own; `prepareSend` rules), forwarding copies it, push says "Sticker"; docs / client / types regenerated.
- **Website**: a sticker message draws as the picture without a bubble (`.row.sticker`, `.b-sticker`); the chat list
  preview says "Sticker". Both production builds pass.
- **App**: ChatService `sendSticker` (same queue as text / photos), recent stickers on the phone; `OcStickerTile`
  (shared with the editor's strip), `OcStickerPanel` (in place of the keyboard), `OcStickerMessage`; smiley in the box.
- **Tests**: 163. Nothing committed.

### 2026-12-14 (later) — step 1: Android build, no guests in the app
- **Android build**: `permission_handler_android` 14.1.1 (pulled by permission_handler 13.0.2) needs Android Gradle
  Plugin 9 and compileSdk 37; the project is on AGP 8.11.1 / Gradle 8.14. The owner set `permission_handler: ^11.3.1`
  (→ android 12.1.0); my temporary override was removed. iOS builds. A first Android build sat at 0 % CPU for 18 min
  (other Gradle daemons from VS Code / Android Studio were running); rebuilt with verbose output.
- **No guests in the app** (owner): StartService opens the live stream only when signed in, starts it on sign-in, stops
  it on sign-out; `asGuest` and Welcome's guest link removed; chat list without guest card / guest menu / guest
  branches (account button → Account); room without guest-only branches. Kept: ChatService's model-level guest checks
  (a session ended by the server still returns to Welcome), the "+N guests" count of website visitors.
- The owner changed `OcEnv.apiBase` to always use the production API (OC_API_BASE is ignored; end-to-end tests that
  pass a local address would now hit production) — left as written.
- `docs/chat-rebuilding.md` §31 added (OddsClub additions to the local-first prompt), then updated for no guests.
- **Tests**: 163 (guest tests replaced: no stream when signed out, stream started on sign-in, account button → Account,
  offline banner for members). Nothing committed.

### 2026-12-14 (later) — step 2: server sync foundations
- **Collections** (server only, read-only in the back office): `sync-counters` (the global sequence), `sync-changes`
  (`seq`, `stream`, `kind`, `entity`, `at`; 14 days), `sync-ops` (run-once records; 7 days). Indexes (unique keys, TTL,
  `stream_seq`) are made by `syncIndexes` at start and awaited before first use: Mongoose built them in the background
  and the first requests slipped past the unique key in testing.
- **Change log**: the existing change hooks (messages, members, matches / board, private-chat requests, rooms, room
  members) write a row before their "nobody listening" early return; a failed log never fails the write.
- **`sync` action**: changes after a cursor, as current state, deduplicated, per viewer's rights (lounge, board
  matches, joined groups, accepted private chats, help chat, own stream; the team: every group and help chat). Reset
  when the cursor is missing, ahead of the server or older than the log. Pages of 300. `hello.cursor` added (taken
  before the snapshot); `hello.me` now from `meOf` (shared with `sync`).
- **Run once**: `opId` on 15 retryable actions (JSON and multipart) via `runOnce`; replay → first answer with
  `replayed: true`; busy → 409; failure forgets; abandoned after 60 s → runs again. Records are written with the
  native driver (Mongoose cast the kept answer to `{}`).
- **Docs**: API docs (`sync`, `opId`, `replayed`, `hello.cursor`), Postman, Dart client and Payload types regenerated;
  `api:check`: no breaking change. `hello.cursor` is optional in the schema: as required, the regenerated app client
  failed 102 tests and would have failed against the current production server. CHAT-MOBILE-API §8.10 added.
- **Checked** on a local scratch MongoDB with a local API: 28 end-to-end checks (reset rules, settle window, dedupe,
  edits, deletes, own `me` only, paging, signed-out viewer; replay, bad opId, opId on another action, three at once →
  one message, retry after failure; a private message reaches both members and no one else). API and website
  type-check; mobile analyzer clean except the owner's two `oc_env.dart` warnings; 163 mobile tests pass. Not deployed;
  nothing committed.

### 2026-12-14 (later) — backend: sign-in by code, devices, E2EE, stories, calls, backup
Owner's choices: one-time code sign-in like WhatsApp / Telegram, **one device per account** (a new device needs the
code shown on the device signed in, or by email), optional two-step password; SMTP email; E2EE for private chats and
private groups; 1-to-1 voice + video calls.
- **Sign-in** (src/chat/auth.ts, collections `auth-challenges`, `member-devices`; member fields `activeDevice`,
  `twoStep*`): `auth-start / resend / status / verify / password / password-forgot / name`, `auth-requests`, `auth-deny`,
  `devices`, `security`, `two-step-set / off / reset-cancel`. Tokens are issued with Payload's session helpers; a new
  device ends every other session (old token → 401 at once), closes its stream after `signedOut`, removes its push
  sign-ups and encryption identity, emails the owner. Codes are HMACed; the copy shown on the other device is sealed
  (AES-GCM). Old `login` / `signup` kept for the website, refused (409) when a device is signed in or two-step is on.
- **Email** (src/chat/mail.ts): SMTP via `nodemailer` (owner to add), dev test inbox `MAIL_TEST=on` → /docs/test-mail.
- **E2EE** (src/chat/e2ee.ts; `e2ee-identities`, `e2ee-prekeys`, `e2ee-inbox`, `chat-files`): key upload / count /
  bundles (one-time pre-keys taken atomically), sealed `send` / `edit` (`cipher`), encrypted attachments (opaque bytes,
  served as application/octet-stream), member-to-member boxes (sender keys), encrypted private groups (`e2ee` on rooms,
  ≤ 200 members on every join path, plain refused), reports carry the reporter's copy (`fromReporter`), no server
  forwarding, push says "New message", `keyChanged` to contacts.
- **Stories** (src/chat/stories.ts; `stories`, `story-views`, `story-media`): post photo / video / text, audiences
  contacts · everyone · selected, 6–48 h, feed, profile, views with reactions, viewers, replies into the private chat,
  delete, clean-up every 15 min.
- **Calls** (src/chat/calls.ts; `calls`): start / get / ring / answer / ice / update / end, history, STUN/TURN
  (coturn REST credentials), 45 s → missed, busy, stale calls settled, call lines in the private chat, ringing push
  (FCM data-only high priority, APNs VoIP with `APNS_VOIP=on`).
- **Backup** (src/chat/backup.ts; `backups`): encrypted upload (owner-only download), info, delete.
- **Shared**: `pushToMember`, sync signals (`stories`, `inbox`, `calls`, `keyChanged`), account deletion clears all of
  it, en + fr texts, `.env.example` (SMTP, TURN, APNS_VOIP), API docs + Postman + Dart client regenerated (api:check: no
  breaking change), CHAT-MOBILE-API §8.11–8.16.
- **Checked** on the local scratch database: 93 new end-to-end checks (all of the above, incl. old token rejected at
  once, codes only usable with the challenge token, keys only for contacts, encrypted files unreadable to others, only
  the owner downloads a backup, missed call after 45 s) + the step 2 sync suites. Found and fixed while testing: opaque
  uploads refused by Payload's type guess, the encrypted-group member cap missing on invite-accept and join links.
  API production build, website type-check, 163 mobile tests pass. Not deployed; nothing committed.

## 2026-12-14 — Website chat closed, sign-in removed, "Get the app" badges

Owner: the chat and accounts live in the mobile app only; the website keeps the board, matches and promo. The chat
backend (`apps/api`) is untouched.
- **Every way into the website chat is closed:** `/<locale>/chat…` (room list, rooms, group and invite links) now
  redirects to `/<locale>#app`. In the engine (`CHAT_CLOSED` in `engine.ts`), old `#chat…` links, leftover chat links
  and invite tokens go to the same card; the match cards' "Event chat" and the match details' "Open the match chat" are gone.
- **Sign-in / sign-up removed:** the `#authSheet` sheet and the chat's account button are out of `Site.tsx`;
  `chatBackend.ts` never opens a sign-in any more.
- **"Get the app":** the nav button and the board's lounge card (`#app`) now show App Store and Google Play badges
  (`src/site/store-badges.tsx`). Links come from the website env `APP_STORE_URL` / `PLAY_STORE_URL` (https only).
  Play defaults to `com.oddsclub.oddsclub`; with no App Store link that badge shows "Coming soon". The texts (`getapp.*`,
  en + fr built in) can be overridden by site strings with the same keys.
- Kept on purpose: the connection to the chat server (it brings the live scores and board matches) and the hidden chat
  markup and code the engine is wired to. They can be removed in a later clean-up.
- Checked locally (scratch database): the redirects, old hash links, nav button, no sign-in or chat link left, no page
  errors, desktop and phone layout. Website type-check passes.

## 2026-12-14 — Website chat code removed

Owner: "remove the hidden chat code from the website too". Only `apps/web` changed; the chat backend is untouched.
- **Engine** (`src/site/engine/engine.ts`, 3,638 → 1,393 lines): kept the board, partners, hero and hero ring, All
  matches, finished matches, match details, biography and the 3D phone; removed the messenger, conversation, composer,
  media, picture editor, themes, wallpapers, fonts, forwarding, rules, people, groups and routing.
- **Chat client gone:** `chatBackend.ts` (1,617 lines, including sign-in, push and groups) was deleted. Live scores now
  come from `src/site/engine/live.ts`, which listens to the same feed (`/chat-api/stream`) for `matches` events only and
  reconnects by itself.
- **Markup:** `Site.tsx` lost the messenger, menu, rules, theme, room, group, answers, person, forward and confirm sheets
  (933 → 477 lines). The toast stays.
- **Styles:** `site.css` 1,858 → 605 lines. Rules for removed elements are gone; the match details' line-up rule
  (`data-side`) is kept.
- **3D phone:** the "community" screen now shows the "Get the app" card instead of lounge messages. Hero matches sort as
  live first, then board order; the "people in the room" ranking is gone.
- **Service worker** (`public/sw.js`): now cancels the browser's push subscription and removes itself, so browsers that
  had chat notifications stop getting them.
- **Other clean-up:** `render-site.tsx` no longer has the chat theme `<style>` or the `chat` argument;
  `getRoomCard` was removed from `web/api.ts`.
- **Checked locally** (scratch database, two sample matches):
  - the board renders and the live feed updates it (a played-in `matches` event);
  - match details open and have no chat button;
  - the All matches page opens and Back works;
  - the 3D phone screens and the old chat redirects work;
  - no page errors.
  - Website type-check and production build pass.

## 2026-12-15 — Backend: the missing server items of chat-rebuilding.md

Owner: "finish the missing server items first". Owner's choices: encrypted stories for contacts / chosen people only
("everyone" stays readable by the team); videos ≤ 2 min / 64 MB, documents ≤ 50 MB. Server (`apps/api`) and a small
website part (`apps/web`); not deployed, not committed. API guide: docs/CHAT-MOBILE-API.md §8.11–8.17.
- **Sign-in link** (§9): the code email also carries `https://<site>/signin#<id>.<secret>` (hashed in
  `auth-challenges.linkHash`); `auth-verify { id, token, link }` accepts it like the code (wrong link = wrong try, works
  once). Website: `/signin` page (not indexed; "open it on your phone", store badges) and
  `/.well-known/assetlinks.json`, `/.well-known/apple-app-site-association` from `ANDROID_CERT_SHA256` / `APPLE_APP_ID`.
- **Story privacy** (§11.3): audience `except`; `story-hide`, `story-mute`, `story-settings` (members' `storyHidden`,
  `storyMuted`, synced as `me`); chosen people who aren't contacts get the story in their feed and their sync stream.
- **Story notifications** (§17): silent data push to the audience on a new story (new `pushSignal`, background push on
  FCM / APNs / Expo); a visible push to the author on a reaction, in each device's language; ended stories logged.
- **Encrypted stories** (§11.9): `sealed` stories with opaque files (`story-files`, SHA-256 checked), text in `cipher`;
  the story key goes author → viewers through `inbox-send` kind `story` (`room: story:<id>`), and `keys-get` allows it.
- **Videos and documents** (§13): actions `video`, `doc` (new `chat-attachments`, file contents checked against the
  type by their first bytes); encrypted files get a `kind` with per-kind limits and a checked `sha256`. Media
  clean-up, media locks, replies, push texts and account deletion handle them.
- **Link previews** (§13): `link-preview` and `send { preview }` (src/chat/preview.ts): server-side fetch protected
  against reaching the server's network (http(s), ports 80 / 443, every resolved address checked at connection time,
  redirects re-checked, 5 s, 512 KB, picture re-encoded); cached a day (`link-previews`), failures 10 minutes.
- **Checksums** (§16): SHA-256 on encrypted chat files, encrypted story files and backups (checked, stored, returned).
- **Edit history** (§5.4): `chat-message-edits` (encrypted like the message, 20 kept), `message-edits { id }`; deleted
  with the message; an account's go with it.
- **Checked** on a scratch database (local API): 71 new end-to-end checks pass; the earlier backend suite (92) and the
  sync suites (21 + 7) still pass; API and website type-check and build; `api:check` finds no breaking change against
  `origin/main`; Dart client regenerated, 163 mobile tests pass.
- **Bugs caught by the tests (fixed):** every public site was refused by the link-preview guard (one block-list held
  both IPv4 and IPv6 rules, and the IPv4-in-IPv6 rule matched all IPv4); a text file sent as "application/pdf" was
  accepted (now the first bytes must match); a damaged upload answered "Something went wrong" (now the type error).
- **Note:** members still can't post links in plain chats (existing anti-scam rule), so server-attached previews are
  for the team; in encrypted chats the phone seals the preview into the message.

## 2026-12-15 — Email settings in the back office

Owner: SMTP should be configured in the back office, not only in `.env`. New page **Settings → Email** (owners only):
server, port, security (STARTTLS / SSL / none), user, password, sender name and address, reply-to, an on/off switch,
"Send test" (to any address, with the unsaved form), "Check and save" (refused when the server rejects the sign-in),
and a status line (package installed, master key, last email sent, last failure).
- Stored in the new global `email-settings`; the password is locked with CHAT_MASTER_KEY (like storage keys), never
  returned (not even to owners through the raw API). Changes apply at once (30 s cache cleared on save).
- `src/chat/mail.ts` uses these settings first and the `SMTP_*` lines of `.env` only as a fallback; `sendMail` and
  `mailReady` now take the Payload instance. Each send records its outcome for the status line.
- Checked locally (scratch database, a local SMTP receiver): no settings → sign-up refused with "can't send emails";
  wrong password → test and save refused with "the user name or password was refused"; right password → test email
  delivered, saved; then a new member's sign-in code arrived through these settings; the stored password is encrypted.
  API type-check and production build pass.

## 2026-12-15 — Phone: local database and sync engine (step 3, first part)

Packages added by the owner: `drift`, `sqlite3_flutter_libs`, `uuid`, dev `drift_dev`. Code generation now needs
`dart run build_runner build --delete-conflicting-outputs --force-jit` (a package uses build hooks, which the default
compiled build script does not support).
- **Database** `lib/services/db/oc_database.dart` (Drift, schemaVersion 1, migration hook ready): `messages` (by id,
  the server's room id, time, JSON), `outbox` (the send queue: opId, clientId, room, kind, payload, the file, the
  message shown meanwhile, state, attempts, next try, last error), `profiles`, `key_values` (cursor, owner).
  Repositories in `oc_repositories.dart`. Registered in the locator (`OcDatabase`, `SyncService`).
- **Sync engine** `lib/services/sync_service.dart`: pushes the queue first (oldest first; a newer message waits behind
  an older one), then pulls `sync` from the cursor (pages while `more`, `deleted`, `reset` → drop the copy and ask a
  new `hello`), each page saved with its cursor in one transaction. One run at a time. Retry: no network, 408, 425,
  5xx → waits (2 s doubling, max 5 min; 409 "busy" 3 s); other 4xx → failed (Retry / Discard). Runs at start-up, on
  each `hello`, when the app comes back, when the network returns (DataService `backOnline`), and on its timer.
- **ChatService**: sending (text, photo, album, voice, sticker) goes through the queue with an opId; offline the
  message now waits (clock) and goes by itself instead of failing; it survives closing the app. Messages from the
  stream, `history` and `sync` are kept; after `hello` the database adds older messages and my queued ones; older
  messages load from the phone when offline. Another account's data is dropped; sign-out empties the database.
  The screens did not change.
- **Bug caught by the tests (fixed):** saving a deleted message threw (wrong list), so a deletion would have stopped
  the save of its whole batch.
- **Checked:** 177 mobile tests pass (163 earlier, 3 updated for the new behaviour: the opId in the send body; offline
  waits instead of failing; 14 new in `test/services/local_first_test.dart`: repositories, same opId on every try,
  restart with a queued message, retry policy, order, photo kept with its file, sync pages / cursor / deleted / pms,
  `reset`, offline older messages, another account, sign-out). `flutter analyze`: only the 2 warnings of the owner's
  `oc_env.dart` edit. Not yet run on a phone.
- **Next in step 3:** rooms / groups / requests in the database, screens on database streams, the other changes
  (react, edit, remove, profile…) through the queue with opIds.

## 2026-12-15 — Phone: step 3, second part

- **The list kept on the phone** (rooms, groups, private-chat requests, me, …): the last `hello` is now kept in the
  database (`key_values`, saved with the messages in `adoptHello`) instead of preferences, and each `sync` page
  writes the lists it sent whole (`pms`, `groups`, `me`) into it in the same transaction as the cursor, so a start
  without network shows them as they were last synced. A copy kept in preferences by the earlier version is used
  once, then deleted. (Guests still keep theirs in preferences: the app has no guests.)
- **Reactions, edits and deletions** go through the send queue with opIds (new kinds `react`, `edit`, `remove`):
  shown at once, wait while offline, shown again after a restart, sent in order; a refusal undoes the change,
  leaves the queue and is shown (the error is thrown as before). Deleting now hides the message at once.
- **Decision:** screens keep reading ChatService (one reactive state, filled from the database and the stream) and
  do not read database streams themselves: nothing is kept twice, and the screens did not change.
- **Checked:** 180 mobile tests pass (2 earlier tests updated for the opId in the react and edit bodies; 3 new:
  offline changes across a restart then sent with their opIds, a refused change undone, the kept list with the
  lists sync changed). `flutter analyze`: only the 2 warnings of the owner's `oc_env.dart`.
- **Next:** settings changes through the queue (profile, chat-prefs, folders, my-teams, pm-policy), then the new
  sign-in screens (code sign-in, device, two-step) on the phone.

## 2026-12-15 — Deleting, and one message from many sources

Owner: delete for everyone must wait for the server's confirmation; delete for me disappears at once, without the
server. Owner-approved: screens read chat data only through ChatService (one state for the UI, database history +
live updates), reconciled by stable message ids so reconnects, retries and incoming events never duplicate a message
or overwrite a newer update.
- **Delete for everyone** (`remove`): no longer optimistic nor queued. Sent with an opId; the message goes only when
  the server says yes; no network or a refusal shows "Could not delete that message" / the server's reason, and the
  message stays.
- **Delete for me** (new, menu "Delete for me" on any message): gone at once, no server call; kept in the new
  `hidden_messages` table, so it never comes back (stream, sync, history, hello, restart). Emptied on sign-out.
- **Newest copy wins.** Server: every message now carries `up` (its `updatedAt`, ms; `toWire` in src/chat/data.ts,
  described in the API docs; Dart client regenerated). Phone: a copy replaces the one shown, or the one in the
  database (conditional upsert), only when its `up` is at least as new; matched by id, and by clientId for my
  message on its way. My queued reactions / edits are applied again on top of an incoming copy.
- **Database version 2** (migration from 1: `messages.up`, `hidden_messages`), tested from a version-1 file.
- **Texts** (strings.ts, en + fr): `chat.delete` now reads "Delete for everyone"; new `chat.deleteForMe`,
  `chat.deletedForMe`, `chat.deleteForMeConfirm`. New keys work at once in English (built-in fallback); run
  `pnpm seed` for French. The changed `chat.delete` text needs `pnpm seed --force-strings` (or an edit in the back
  office) where the old "Delete" is already stored.
- **Checked:** 187 mobile tests pass (7 new: delete for everyone offline / refused / confirmed, delete for me kept
  out everywhere, the menu, older copy never wins on screen and in the database, the same message from stream /
  history / retry once, a queued reaction kept on top, the version 1 → 2 update). `flutter analyze`: only the owner's
  `oc_env.dart` warnings. API type-check passes; `api:check`: no breaking change against `origin/main`.

## 2026-12-15 — Phone: settings through the send queue (step 3 done)

- Pins, archive, followed teams, folders, "who can write to me" and the profile (name, colours, remove photo) are
  shown at once, wait in the send queue while offline (new queue kind `setting`: the call and its body, with the
  values before), are shown again after a restart / a new hello / a sync that replaced my lists, and are sent in
  order with their opIds. A newer whole value (teams, folders, pm-policy) replaces one still waiting. A refusal puts
  the values back and is thrown as before (toast); once sent, the server's answer (pins / archive, teams, folders)
  is kept unless a newer change of the same kind still waits. The pin / archive rules match the server's.
- Checked: 189 mobile tests pass (1 updated for the opId in the my-teams body; 2 new: all six settings offline →
  restart → sent in order with their opIds, two team changes sent as one; refusals undone and the server's answer
  kept). `flutter analyze`: only the owner's `oc_env.dart` warnings.
- Step 3 (local database, send queue, sync) is done. Next: the new sign-in screens (code sign-in, device, two-step).

## 2026-12-15 — Phone: sign-in by code, one device, two-step password

- Owner's choices: members sign in only by code (the password sign-in, create account and forgot / reset screens are
  removed from the app; their files are deleted); back-office accounts keep a small "Team sign-in" link (email +
  password). The new screens have no designs: built in the V2 Sign-in look from the shared widgets, no new style.
- Screens: A4 email → "Send code"; A4c the code (6 digits, sent by itself when complete; resend after the wait;
  "send it by email instead" when the code went to the account's other device, whose name is shown; "use another
  email"); A4p the two-step password (with its hint; "Forgot it?" says when it will be removed); A5 is now the name
  of a new account (name, colours, 18+ / rules); A4t team sign-in.
- Services: `DeviceService` (a stable id per install, sent with `auth-start`), `SessionService` code flow
  (startCode / resendCode / verifyCode / twoStep / forgotTwoStep / finishName / openLink; password sign-up and reset
  removed), `SecurityService` (a code asked elsewhere → dialog → "It wasn't me" = auth-deny; `signedOut` replaced →
  signed out here with the reason), `DeepLinkService` (https://<site>/signin#… opens the code screen's sign-in).
- Sign-in link on the phone: Android intent filter with autoVerify for `https://<ocSiteHost>/signin` (gradle
  property `ocSiteHost`, default localhost) and Flutter's own link handling turned off; iOS `Runner.entitlements`
  with `applinks:$(OC_SITE_HOST)` (set in ios/Flutter/*.xcconfig, default localhost), FlutterDeepLinkingEnabled off.
  The website's files need ANDROID_CERT_SHA256 / APPLE_APP_ID (apps/web/.env.example).
- Texts: ~29 new `auth.*` keys (en + fr) — English works at once; `pnpm seed` for French.
- Tests: the account tests rewritten for the code flow (17 view-model tests: device sent, code by email / on the
  other device, wrong code, link opened, two-step, new account, team sign-in, code asked elsewhere refused, signed
  out by another device, offline). The end-to-end tests sign in by code, read from the dev API's test mailbox
  (`MAIL_TEST=on`, GET /docs/test-mail); the team test uses Team sign-in.
- Checked: all mobile tests pass; `flutter analyze` (lib, test, integration_test): only the owner's `oc_env.dart`
  warnings; the Android manifest merges with the link filter. Not run on a phone.
- Not done: the Security screen (devices list, two-step on / off / reset cancel) — the server calls exist.

## 2026-12-15 — Phone: Security screen (J10)

- Account → Privacy → **Security** (V2-Security look, adapted to the owner's sign-in decisions):
  - Signing in: "Two-step password" On / Off with its hint → **J10b** page: turn on (password twice, optional
    hint), change (current + new) or turn off (current, then a confirmation). Checked on the phone first (8+
    characters, the two match, the hint must not contain the password); the server's errors go under their field
    (wrong current password, locked for a while).
  - A pending removal ("forgot it" on another phone) is shown at the top with "Stop it, it wasn't me"
    (`two-step-reset-cancel`).
  - Signed in on: this phone, app version, since when; the note "one phone at a time". Earlier devices with how
    they ended (signed out / replaced by another device / by the team) and when.
  - Danger zone: blocked people, delete account (the existing screens).
  - Not built: the design's "Lock the app" (face / fingerprint): needs a package (`local_auth`), owner to decide.
    The design's "Password · Change" and session list don't apply any more (code sign-in, one device).
- `SecurityService` now also holds the security state and devices (reactive), forgotten on sign-out;
  `OcFormat.date` / `dateTime` (one date format, also used by A4p).
- Texts: 32 new `app.security.*` / `app.twoStep.*` keys (en + fr) — `pnpm seed` for French.
- Checked: 198 mobile tests pass (9 new: Account → Security; states and devices; stop a removal; offline; turn
  on with the phone's checks; change with a wrong / right current password; turn off with confirmation;
  forgotten on sign-out; both screens in every style). `flutter analyze`: only the owner's `oc_env.dart` warnings.
  API type-check passes.

## 2026-12-15 — Phone: end-to-end encryption started; handoff written

- Owner's choices: the phone's chat database is encrypted at rest (SQLCipher); E2EE built all at once (private
  chats, attachments, encrypted private groups). Packages added by the owner: `libsignal_protocol_dart`,
  `pointycastle`, `sqlcipher_flutter_libs` (but see NEXT-STEPS A1: version 0.7.0+eol is empty; 0.6.8 is needed).
- Written (not yet tested on its own, not run on a phone): database v3 (`e2ee_store`, `e2ee_plain`),
  `E2eeRepository`, `OcSignalStore`, `OcEnvelope` / `OcFileCrypto` (AES-256-GCM), `E2eeService` (keys, seal / open,
  group sender keys through `inbox`, key changes, security codes, encrypted attachments), sealing in the send queue
  (messages and edits), `ChatService.messages()` shows opened messages, `report` sends `plain`.
- API description: `send` / `edit` `cipher`, `send` `file`, `report` `plain`, `room-create` `e2ee`, `sync` signals;
  Dart client regenerated; `api:check`: no breaking change.
- Tests: helper registers `E2eeService` (default: nobody has keys); one timing test made robust. 198 pass;
  `flutter analyze`: only the owner's `oc_env.dart` warnings.
- **`docs/NEXT-STEPS.md`**: the goal, the owner's rules, how the code is laid out, and the ordered task list (E2EE
  A1–A11, owner actions, then push / stories / calls / backup). Linked from CLAUDE.md.

## 2026-12-15 — Phone: end-to-end encryption finished (A1–A10)

- Picked up from `docs/NEXT-STEPS.md`. Another session had added the SQLCipher packages, the database opener, the
  texts, the security code page and the lock icon, and had started the tests. It left 4 compile errors in `lib`
  (missing imports, a wrong button kind, a missing `isLocked`). The top of `e2ee_test.dart` (fake relay, two-phone
  helper) was also missing. Both fixed.
- **A2 database encryption, made robust:**
  - SQLCipher is now also loaded in the background isolate (`isolateSetup`), without which Android couldn't open the
    file.
  - The old-Android workaround is awaited.
  - A plain file is encrypted once, and its schema version is kept.
  - A file that opens neither way is deleted (no double dispose, no half-moved file).
  - With no SQLCipher available, the database is kept in memory only, never a plain file.
- **A8 encrypted groups:**
  - Room form: an "End-to-end encrypted" switch, only for a group joined by request or invite that isn't public. It
    turns off when those change, forces preview off, and is sent as `e2ee: true`.
  - Editing an encrypted group hides the choices the server would refuse.
  - Group info shows "Encrypted group".
  - `E2eeService.membersChanged` is called from `refreshGroups` when an encrypted group's member count changes.
- **A9 forwarding sealed messages:** `ChatService.forward` sends what this phone shows again through the send queue.
  It is sealed again where needed, the attachment is re-encrypted, and the envelope carries `fwd`. The same checks
  as the server apply: locked, no-save, and not yet downloaded.
- **A10 docs:** CHAT-MOBILE-API §8.12 "The phone side" (envelope, file format, address, sender keys, queue, codes,
  forwarding), MOBILE-APP-DESIGN §7 (`e2ee_service`), ENCRYPTION.md §9b (server-side vs end-to-end).
- **Texts:** `rooms.e2ee`, `rooms.e2eeHint`, `rooms.e2eeNeeds` (en + fr). Run `pnpm seed` for French.
- **Checked:** 212 mobile tests pass. There are 2 new ones: forwarding a sealed message across three phones, and the
  encrypted-group form rules. `flutter analyze` shows only the owner's `oc_env.dart` warnings. The API type-check
  passes.
- **Left:** A11, two real phones after deploy; the first device build should confirm SQLCipher links.


## 2026-12-15 — The app is now TalkBie (name, icons, green theme, new start page)

- **Name:** the visible name is TalkBie everywhere in `apps/` and `docs/` (texts, emails, back office, app labels, iOS
  `CFBundleDisplayName`/`CFBundleName`, Android label). Old progress entries above keep the old name as history.
  **Not renamed on purpose** (technical ids, changing them breaks things): the folder and Dart package `oddsclub`,
  the Android `applicationId` / iOS bundle id `com.oddsclub.oddsclub`, test emails `*@oddsclub.test`, the database
  and Redis prefix, the `oddsclub` palette id. Renaming the bundle ids is cheapest now, before the Firebase files and
  the Apple key are made: **owner decision**.
- **Icons:** from `~/Downloads/talkbie_app_icons`: all iOS AppIcon sizes, Android legacy `mipmap-*` plus an adaptive
  icon (`drawable-xxxhdpi/ic_launcher_{foreground,background}.png`, `mipmap-anydpi-v26/ic_launcher.xml`). The 512 px
  Play Store icon was not copied into the project (it is for the store listing).
- **Logo in the app:** `OcLogo` now draws `assets/brand/talkbie_mark.png` (the mark cut out of the 1024 icon, white on
  transparent, tinted with the theme colour). The old "1:1" bubble painter is gone.
- **Default theme:** the `meadow` palette (green on sand) is the default and first in the picker, now labelled
  "TalkBie" / "TalkBie night". The old claret theme stays, labelled "Claret" / "Claret night". Changed in
  `design/mobile/tokens.json`, then `dart run tool/gen_tokens.dart`.
- **Start page:** the football picture is replaced by `OcChatHero` (a chat that plays by itself, 12 s loop, still when
  "reduce motion" is on). New title "Every chat, in one place." and intro that makes live match rooms an add-on; new
  texts `app.hero.*` (en + fr).
- **Test fix:** the e2ee attachment test waited a fixed 30 ms for the download and failed when the machine was busy;
  it now waits for the download. This was the flaky test seen earlier.
- **Checked:** 212 mobile tests pass (two full runs), analyzer clean, API type-check passes.
- **Owner to do:** in the real back office set Site name to "TalkBie" (the stored value stays as it was until changed),
  then run `pnpm seed --force-strings`; decide on the bundle ids; the web site still has the old look and its own
  icons/favicon (not touched).
- **Spelling and colour of the name (same day):** the name is written **TalkBie** everywhere (texts, docs, labels). In the
  app "Bie" is drawn in the theme's action colour by one helper, `OcBrand.spans` (`lib/ui/widgets/common/oc_brand.dart`),
  used by `OcLogo`, `OcScreenTitle` (title, second half, intro) and `OcRichText` (every text with markup). A plain `Text`
  that holds the name (a dialog, a button, a notification, an email) cannot be coloured: to colour one, draw it with
  `OcRichText` or `OcBrand.spans`. Test: `test/unit/oc_brand_test.dart`. 214 mobile tests pass.

## 2026-12-15 — Bundle id com.talkbie.app, one way in, no team sign-in on the phone

- **Bundle id:** `com.talkbie.app` for Android (`namespace`, `applicationId`, `MainActivity.kt` moved to
  `kotlin/com/talkbie/app/`) and iOS (`PRODUCT_BUNDLE_IDENTIFIER`, RunnerTests `com.talkbie.app.RunnerTests`), and in the
  web site's app links (`ANDROID_PACKAGE`, store badges, assetlinks / apple-app-site-association comments). The Dart
  package name stays `oddsclub` (an internal name). The simulator build installs as `com.talkbie.app`.
- **One way in:** the start page has one button, "Get started" (`app.getStarted`). The email step is one screen
  ("Sign in or join / in one step."); after the code the server already says what comes next (`auth-verify` →
  `done` signed in, `password` two-step, `name` new account → the name step), so nothing is chosen up front. Removed:
  "Create account" / "I already have an account", the `join` flag, `app.signUpTitle*`, `auth.emailIntroJoin`,
  `app.haveAccount`.
- **No team sign-in on the phone:** removed the screen (`team_sign_in`), its route, the "Partner team?" link,
  `SessionService.signInTeam`, the A4t tests and `integration_test/team_test.dart`, and the texts `auth.teamSignIn`,
  `auth.teamTitle*`, `auth.teamIntro`. The API's team login (`/api/users/login`) and its generated client stay.
  **Left over, now unreachable from the phone:** the team inbox and team-only screens in the app and the `team` flag
  of `SessionService`; decide whether to delete them.
- **Checked:** 213 mobile tests pass, analyzer clean, API type-check passes.

## 2026-12-15 — No age limit in the chat

- It is a chat with football scores, not betting, so every age may join. Texts changed (en + fr): `rules.agree` ("I agree to the
  house rules."), `app.err.agree`, `auth.signUpIntro`, `auth.newAccountIntro`, `auth.signUpIntro2` (no "18 or older"),
  `chat.rulesLink` and `chat.pinned.body` (no "18+"). The "18+ only" rule is removed from the seeded house rules
  (`apps/api/src/seed/seed.ts`) and from the scratch database. The sign-up checkbox now only accepts the house rules.
- **Owner:** the seed fills the rules only when the list is empty, so in the real database remove the "18+ only" rule in
  the back office (Chat settings → rules), then run `pnpm seed --force-strings`.
- **Not touched:** the odds website's own texts (`features.safe.body`, `join.small`, `board.note`, `welcome.foot`,
  `phone.*`): they are about betting on the website, which keeps its 18+ notice.

## 2026-12-15 — Team inbox removed from the phone

- Deleted the team inbox screen (`team_inbox`) and its route, the inbox button in the chat list header, and the
  `team` flag of `SessionService` (and the `team:` argument of `_keep`; the old `oc.session.team` key is cleared when
  signing in or out). The account screen is now always the member's: no "edit in the back office" branch.
- Texts removed (en + fr): `app.teamInbox`, `app.waitingTab`, `app.waitingCount`, `app.noThreads`, `auth.editInBackOffice`.
- Test: the inbox build test is gone from `test/viewmodels/team_test.dart` (the service-level team tests stay).
- **Still in the code, no screen uses it:** `ChatService` keeps the help-thread and report-count logic (`waitingThreads`,
  `loadThread`, `reportsOf`) and `ChatService.canEdit`. It is shared with sync and the conversation screen
  (`sup:` rooms, "Reported by n" under a bubble); remove it only after deciding that staff never use the phone at all.
- **Checked:** 212 mobile tests, analyzer clean, API type-check passes.

## 2026-12-15 — Per-device key: tokens renew without a code

- **Why:** a member token lasted 30 days; after that the person had to ask for a code again. WhatsApp keeps a registration
  that does not expire. Now each phone has a key and renews its short token by itself.
- **Server** (`apps/api/src/chat/auth.ts`): `device.key` of `auth-start` → `auth-challenges.deviceKey` → `member-devices.publicKey`
  (+ `lastProofAt`) when the sign-in ends. New actions `session-renew` (public: the signed proof is the sign-in; 401 gone,
  409 clock, 429, one proof once) and `device-key-set` (a session from before keys; once). Member tokens now last **3 days**
  (`Members.ts`). New texts `auth.err.deviceGone`, `auth.err.clock` (en + fr). Documented in `openapi.ts` / `schemas.ts`;
  `pnpm api:docs` regenerated the Dart client, `docs/api/*` and the Postman collection. Docs: CHAT-MOBILE-API §8.11.
- **Phone:** `DeviceKeyService` (P-256 with pointycastle; private key in secure storage, `oc.device.key`), `OcRenew`
  (`lib/models/oc_renew.dart`), `SessionService.restore/renew/ensureFresh` (one renewal at a time; offline or a wrong clock
  keeps the sign-in), `OcHttpTransport.onUnauthorized` (a 401 renews and repeats the call once; the renew call sends no
  token and never loops), the live stream renews before connecting and after a 401. `OcLimits.refreshBefore` is 1 day.
- **Checked:** 224 mobile tests (12 new: the key, renewal, offline / revoked / clock, old sessions getting their key, one
  renewal at a time, the network layer's retry); API type-check passes. A phone-made signature verifies in Node's crypto
  (interop). **End to end against the local API** (a scripted phone): sign in with a key, renew, old token stops, same proof
  twice refused, 10 minutes off gives 409, another phone's proof refused, a second phone replaces the first, the first can
  no longer renew, a key cannot be replaced, and after sign-out the key stops working. 14 of 14.
- **Owner:** the real database needs nothing (the new fields appear with the first sign-in). Phones signed in before this
  version give their key to the server at the next app start, then renew by themselves. Not done: a hardware-bound key
  (Secure Enclave / StrongBox) through a platform channel.

## 2026-12-16 — Voice fixes, motion in the chat, videos and documents

- **Voice:** a paused message goes on where it stopped (the player kept it; before, a tap loaded it again from the start).
  The bubble shows progress (played bars full, the time counts up) and a tap or drag on the waveform goes there
  (`OcVoiceView`: `position` stream, `onSeek`). The recording bar slides in and out; the red dot breathes. A recording stops
  and is sent at `chat.voiceMax` (new text `app.recordLimit`). Leaving the chat stops playback.
- **Chat motion:** the message menu lifts the message from where it is in the list (buzz + `from` rect, `_Lift`); a new
  message rises in (`OcPop`, only when written in the last 8 s; rows are keyed by client id so nothing replays); the list
  scrolls to my own message after I send (`ConversationViewModel.sends`); the microphone and Send swap with a short scale.
- **Photo viewer:** the hero flight uses a cover-fit shuttle (no jump on the first frame); double tap zooms to 2.5x and
  back; the swipe-down switches off while zoomed (it used to stay on).
- **Videos and documents (owner installed `file_picker`, `video_player`, `video_thumbnail`, `open_file`, `video_compress`):**
  bubbles (`OcVideoView`, `OcDocView`), the `+` menu entries, picking + squeezing + first frame (`MediaService.pickVideo` /
  `pickDocument`, `OcMediaLimit` for the limits), the send queue kinds `video` / `doc`, the `video` / `doc` API calls in
  `SyncService`, sealing for encrypted chats (`OcEnvelope.video/doc`, `OcSealedFile.name/mime/size`, `E2eeService.openSealed`:
  big sealed files download on the first tap), `VideoPlayerView`, opening documents with the phone's viewer. Forwarding them
  is off for now. Docs: CHAT-MOBILE-API §8.17 "on the phone".
- **Checked:** 243 mobile tests (new: viewer zoom, menu lift, motion, voice view, attachments, plain and sealed video /
  document send); analyzer clean; API type-check passes. **Not tried on a device:** picking and compressing a real video,
  playing it, opening a document; the first iOS build with the new plugins.
- **Videos, finished (same day):** *Record a video* (camera), Save to phone in the video player (`MediaService.saveVideo`),
  and forwarding a video or document by the phone (`ChatService._forwardSealed` now also for plain ones: `_fileOf` brings the
  file, checks `sha256`, sends it again through the queue). Gallery file names now start with `talkbie-`. 245 tests.
- **Voice recording, finished (2026-12-16):** hold the microphone to record (let go sends, slide left throws away, slide up
  locks), and *listen first* (the tap bar's pause button keeps the file and shows a bar to play, drag, delete or send it).
  `_HoldMic` + `OcHoldBar` + `OcDraftBar` (oc_composer.dart), `MediaService.stopForReview`, `OcRecording.path`,
  `ConversationViewModel.holdStart/holdRelease/reviewRecording/sendDraft`. New texts `app.slideCancel`, `app.slideLock`,
  `app.listenFirst`. 251 tests. Not tried on a real finger: the slide distances (90 / 80 pt) are a first guess.

## 2026-12-16 — Terms and agreements replace the house rules (mobile + API)

- Mobile: the House rules screen is now **Terms and agreements** (`views/terms/`, read-only, "Got it"). New members tick "I agree to the Terms and Agreements" on the sign-up screen (it links to the screen); the account page row opens the same screen. Removed: the accept-before-first-post gate (`OcGate.rules`, `rulesAccepted`, `rulesDone`), the "House rules" link/pinned item, the start page's "House rules apply · 18+" line.
- API: posting no longer needs `rulesAcceptedAt` (existing members who never accepted are not blocked). The back office list (Chat settings) is labelled "Terms and agreements" and is the content of the screen. Texts: `rules.*` → `terms.*`, removed `chat.rulesLink`, `chat.readRules`, `chat.gate.rules`, `chat.pinned.title`, `welcome.foot`; `app.err.agree` and `app.why.sellingHint` reworded (en + fr). Room rules (set per room) are unchanged.
- The app name is fixed in the app (`constants/oc_brand.dart`): the server's Site name no longer changes it.
- Needs: deploy + `pnpm seed --force-strings` on the real server; a new app build.
- Back office: new page **Terms and agreements** (`/admin/settings/terms`, `views/terms-settings.tsx`, action `saveTerms`) edits the list that the app's Terms screen shows (the `rules` field of Chat settings; the House rules card left Chat settings). Default terms (8 sections, en + fr) in `seed/seed.ts`; the seed also replaces the old six default house rules when they are untouched. API docs and the Dart client regenerated.
- Sign-in: a name or password step that sits open more than 10 minutes after the code was accepted now answers `auth.err.expiredStep` ("This took too long…", en + fr) instead of "This code has expired"; the app shows it as a toast and goes back to the email step. A general form error goes under a field only on the email, code and password screens (`noticeField`); other forms use the toast. Not tried on a phone.

## 2026-12-16 — Play release signing and build scripts (mobile)

Copied from the way the sister project does it (`bazame-mobile/tool`), adapted to TalkBie: `apps/mobile/tool/create_upload_key.sh` (creates the upload key outside the repository, `~/.talkbie/android-upload/`), `apps/mobile/tool/build_play_bundle.sh` (builds the `.aab` against the production API, refuses http/local addresses and a missing key, checks the bundle's signature), release signing in `android/app/build.gradle.kts` (`TALKBIE_ANDROID_KEY_PROPERTIES` or an ignored `android/key.properties`; no key = release APKs still build, debug-signed; a Play bundle without the key stops with an error), and `docs/PLAY-RELEASE.md`. Tested with a throwaway key (deleted): no-key refusal, bad addresses refused, bundle built and its signature matched. The owner still has to create the real key (it asks for a password) and back it up. Not copied (they do not apply to a monorepo whose API client is generated by `pnpm api:docs` and whose texts come from the server): `check_contract.py`, `generate-api-client.sh`, `sync-api-contract.sh`, `l10n_sync.py`, `sync-design-system.sh`.

## 2026-12-16 — Play Store pictures (mobile)

`apps/mobile/store/play/`: `icon_512.png` (the owner's icon pack), `feature_graphic_1024x500.png`, `screenshots/phone_1..4` (1080×1920: start page, chat list, a conversation, live matches), made like the sister project's `store/play`: `test/tool/render_store_test.dart` draws the real screens with the real fonts and icons (made-up people and matches; skipped unless `OUT=<folder>` is set), `make_screenshots.py` frames them on the brand green with a two-tone headline, `make_feature_graphic.py` draws the mark, the name and a tagline. README in the folder says how to redo them. No emoji in the pictures (a test has no colour-emoji font). Checked by eye on the files.

## 2026-12-17 — Bottom menu like WhatsApp; football and streaming hidden (mobile)

- `constants/oc_features.dart`: `OcFeatures.matches`, `.streaming`, `.calls` (all false for now) switch off what waits for its integration. Off: the Matches/Live/Upcoming tabs and cards in the chat list, the catch-up card, the Matches/Watch/Radio/Calls tabs of the bottom menu, "My teams" and "My predictions" in Settings. Nothing deleted: turn a switch on and it returns.
- Bottom menu = `OcHomeTab` list built from the switches: **Chats**, then what is on, then **Settings** (the account page embedded as a tab, `AccountView(embedded: true)`, kept alive beside the chat list in an `IndexedStack`). Text `app.dock.settings` (en/fr). The avatar button in the chat list header still opens the account as before.
- Tests: new menu test, chat-list tab expectations updated. Next: the database-first rework (screens read from Drift `watch` streams, no loading circles).

## 2026-12-17 — Database-first, stage 1 (mobile): no loading on the chat list and conversation
- Chat list: the skeleton is gone. The filter tabs always show; with nothing stored and no first answer yet, a quiet "Connecting…" line shows instead of rows (the stored list shows at once on every later start).
- Conversation: the spinner at the top is gone (a small empty gap while older messages exist; "start of the chat" note when none are left). Older messages are asked for earlier (1500 px before the top, was 300).
- `ChatService.loadOlder` reads the phone's database first (`MessageRepository.older`); the server is asked only when the stored page has nothing new.
- Tests: `test/services/database_first_test.dart` (older from the database with no `/history` call; a new start offline shows the stored chats and messages; no spinner/skeleton on the chat list before the first answer). 259 tests pass, analyzer clean. Not tried on a phone.
- Still to do (stage 2): save every live event (groups, people, read marks, receipts) to the database as it arrives and have the screens watch the database, instead of patching the kept `hello` now and then.

## 2026-12-17 — Database-first, stage 2a (mobile): live changes are saved to the phone as they arrive
- Every change from the live stream that is not just presence or the match board (chat requests, groups, receipts, threads, agent, moderation lists, people) is saved to the phone's database half a second later (one write for a burst), and at once when the app goes to the background (`ChatService.rememberNow`, `SyncService.remember`). The next start shows what the screen showed, with no wait for the server. Before, only a `sync` page or a new `hello` updated the kept copy.
- Test: a chat request from the stream is still there after a restart with no server answer. Analyzer clean.
- Still to do (stage 2b): screens watching Drift streams instead of the in-memory copy; separate tables for chats, groups and people instead of one kept `hello`.

## 2026-12-17 — Start opens at once when the configuration is on the phone (mobile)
- `StartService.start`: when a configuration is already kept (every start but the very first), the first screen (chat list or start page) opens without waiting for the server; the fresh configuration is fetched in the background (new texts show as they arrive). The minimum-version check runs on the kept configuration first and again when the fresh one comes (Update screen then). First start with no kept copy still waits, as before.
- Tests: two new in `test/unit/update_required_test.dart`. Tried on the iPhone simulator before this change: stage 1 (no skeleton or spinner) works; this change not yet tried there.

## 2026-12-17 — Database-first, stage 2b (mobile): search runs on the phone, like WhatsApp
- `MessageRepository.search` (SQL on the phone: message text, and the text of encrypted messages opened on this phone; `%` and `_` typed are words, not wildcards), `ChatService.searchMessages` (database + what is only in memory), `reach`/`reachWithContext` (bring a far result into the conversation from the phone; the page above it from the phone only, never the server).
- In-chat search: no more fetching 3 older pages from the server first; results come from the phone at once and the conversation loads back to the result. `loadOlder(phoneOnly:)` added.
- Global search: a new "Messages" section (Everything filter) lists messages holding the words, newest first ("You: …" / "Ben: …" in groups); a tap opens the chat with the search on and that message shown (`ConversationView(searchFor, atMessage)`). Text `app.search.messages`.
- Also: "1 result for …" (new `app.resultFor`), and the Matches search filter hidden while matches are switched off.
- Tests: 4 new in `database_first_test.dart`; `search_chat_test.dart` now expects no server call. All pass. Tried on the iPhone simulator (local API): sent a message, found it in global search, tapped it, the chat opened on it highlighted.
- Limit: case is ignored for plain letters only (SQLite LIKE): "école" does not find "École".

## 2026-12-18 — No pull-to-refresh; groups and channels open from the phone (mobile)
- Chat list: pull-to-refresh removed (the list is the phone's own copy, kept up to date by the stream and the sync); `ChatListViewModel.refresh` removed.
- Group / channel info, the members list and the invite link: the last server answer is kept on the phone (`KeptAnswerRepository`, KeyValues rows `kept:info:<id>` · `kept:members:<id>` · `kept:invite:<id>`, wiped at sign-out) by `RoomService`; the screen shows it at once, then the fresh answer. Offline with a kept copy: no error. Skeletons removed there (first open ever: an empty moment).
- Stories: not in the app yet (server API §8.13 is ready; no screens, no design). Needs a design preview first.
- Test: groups_test "kept on the phone, shown at once next time, even offline". All tests pass, analyzer clean. Not tried on the simulator.

## 2026-12-18 — Stories in the app

- New `StoryService` (lib/services/story_service.dart): the feed is kept on the phone (`kept:stories`) and shown first; it refreshes on `hello`, `stories` and `storyView` events. Watching and reactions are queued on the phone (`kept:storyUnsent`) and sent when online.
- Chat list: a Stories row at the top ("My story" with a + menu: Text, Photo, Video, Camera, Story privacy; then people, unseen ring first, muted last and faded).
- New screens: story viewer (bars, tap back/forward, hold to pause, swipe down to close, swipe up to reply, cube turn between people, reactions and reply, delete/mute), New story (text on a colour, photo, video ≤ 60 s / 50 MB, camera; who sees it, 6/12/24/48 h, allow replies), Viewed by, pick people, Story privacy (hide from, muted).
- Conversation: a reply to a story shows "Your story · Text" / "{name}'s story" above the message.
- Texts `stories.*` in English and French; 6 new tests (test/services/stories_test.dart). 273 tests pass.
- Tried on the iPhone simulator against the local API (Ana in the app, Ben through the API): post, ring, watch both of Ben's stories with auto-advance, fire reaction and reply reached Ben, "Viewed by 1" list with the reaction.
- Not done: sealed (encrypted) stories are skipped in the app; the ring does not turn slowly as in the design; Story privacy is only in the + menu.

## 2026-12-18 — Stories: full-cover viewer, 3D cube, editor

- Viewer: a sheet over the whole screen (slides up, the status bar hides, the chats show behind it while it is swiped down). Swiping sideways, or going past someone's last story, turns a 3D cube with the turning face darkening.
- Editor (WhatsApp / Telegram-like, full screen and dark): text stories get "Aa" (three fonts: Sofia Sans, Sofia Sans Extra Condensed, IBM Plex Sans) and the colour; photos and videos get emoji stickers, text (font, colour, text on a colour box), the pen (9 colours, undo) and, for photos, a quarter turn. Pieces are dragged, pinched, turned, and thrown on the bin; a tap on a text changes it. Who sees it / how long / answers moved into a settings pill that opens a dialog.
- A photo goes with everything painted in (PNG, at most 1080 wide). A video goes untouched, with what was put on it as a transparent `overlay` picture the viewer shows over it.
- Server: stories take `font` (text stories: sans · condensed · plex) and `overlay` (videos); both come back in the feed. API docs and the Dart client regenerated; Payload types regenerated.
- Texts `stories.font/rotate/stickers/addText/draw/undo/highlight/dropToRemove/settings` (English, French), seeded locally.
- Tests: 275 pass (2 new: painted photo / video overlay / font; the editor with a sticker, a text changed by a tap and the settings dialog). The local API answers `font` (checked with Ben's and Cleo's test accounts). Not seen on the simulator: it was in use by another app.

## 2026-12-18 — Menus as sheets, home tabs like WhatsApp, call history

- **Owner decisions (2026-12-18):** menus open as **bottom sheets** like WhatsApp/Telegram (the 2026-12-14 "no sheets" rule is reversed); the bottom menu is **Chats · Updates · Groups · Calls**, Settings behind my picture; **real calling** is to be built.
- **Sheets:** `showOcMenu` (and `MenuService`) open a bottom sheet (grab handle, title, actions, drag down or tap outside to close) when the menu has no preview. A long press on a message or chat row keeps the lift with reactions, as WhatsApp and Telegram do.
- **Tabs:** `OcHomeTab` = chats, updates, groups (+ matches / watch / radio when switched on), calls. Updates = the stories (moved out of the chat list) then the channels I follow; Groups = "New group" then my groups (channels excluded); Calls = the history. All tabs share the chat list's row builder and stay alive in an `IndexedStack`. `OcFeatures.calls` is on.
- **`CallService`:** the call history kept on the phone (`kept: calls`), refreshed on `hello`, `call` and `callEnd`; remove from history at once, then `calls-delete`. Calling back shows "coming soon" until the call engine exists.
- **Texts (EN/FR):** `app.dock.updates`, `app.dock.groups`, `updates.channels`, `updates.noChannels`, `groups.new`, `calls.none/missed/incoming/outgoing/voiceCall/videoCall/remove`. Seeded locally (12 created).
- **Tests:** 276 pass (new `test/services/calls_test.dart`; tabs and sheet checks in `chat_list_screens_test` and `stories_test`). Not seen on the simulator (it was in use).
- **Simulator, story editor:** photo picker → editor, stickers grid, placing and dragging a sticker with the "Drop here to remove" bin all worked. The app crashed once (SIGSEGV) exactly when maestro's driver shut down ("Automation Mode has been disabled"); not reproduced since. Text, draw and send not checked on screen yet.
- **Waiting on the owner:** `flutter pub add flutter_webrtc` (in `apps/mobile`) for placing and answering calls.

### Same day, later — real calling (voice and video)

- `flutter_webrtc` added by the owner. **`OcCallEngine` / `WebrtcCallEngine`** (`lib/services/call_engine.dart`): microphone / camera, the peer connection with the server's ICE servers, offer / answer, candidates (kept until the remote side is set), mute, camera, flip, speaker, the two video views.
- **`CallService`** now places, rings, answers, declines and ends calls (one at a time; a second incoming call gets `busy`), sends candidates in 120 ms batches, answers `callSdp` offers, shows why a call ended for 1.2 s. Permissions asked first (texts `calls.needMic` / `calls.needCamera`).
- **`CallView`** (full screen, dark): their picture blurred behind (or their video), name, "End-to-end encrypted", status / timer; Decline / Accept when ringing; speaker, camera, flip, mute, end during the call; my camera in a corner.
- **Entry points:** Calls tab call back; video and voice buttons in a private chat's header (`canCall`).
- **Native:** Android `CAMERA`, `MODIFY_AUDIO_SETTINGS`, `CHANGE_NETWORK_STATE`, Bluetooth; iPhone background audio, permission texts mention calls.
- **Texts (EN/FR):** 19 `calls.*` keys; seeded locally. **Tests:** 280 pass (call flow out and in, busy, decline, no microphone, the call screen). Not tried between two real phones yet.
- **Still to do:** ringing when the app is closed (CallKit + VoIP push on iPhone, full-screen notification on Android), a ringtone, a TURN server on the real server (`TURN_URLS` + `TURN_SECRET`).
- **Calls keep up with the network (owner asked):** reconnect without hanging up when the link drops or the phone changes network (ICE restart by the caller through `call-update`, "Reconnecting…", 20 s limit), "Poor connection" from WebRTC's statistics (two bad looks in a row), video keeps its frame rate first (`MAINTAIN_FRAMERATE`). `DataService.networkChanged` added (one network watcher for the app). Texts `calls.reconnecting`, `calls.poor` (EN/FR). 283 tests pass (3 new).
- **iPhone build:** the WebRTC library (655 MB) broke off on every normal download; it is being fetched with resume into `apps/mobile/ios/.webrtc/` (git-ignored), and the Podfile uses `WebRTC-SDK.local.podspec` when that copy is there.

### 2026-12-18 — Ringing when the app is closed (server part)
- `push-subscriptions` has a new `voip` field: an iPhone's PushKit token, sent with `push-subscribe { native: { kind: 'apns', token, voip } }`.
- An incoming call to an iPhone goes to that VoIP token as a VoIP push (`APNS_VOIP=on`), so CallKit rings even when the app is closed. Before, the server sent the VoIP push type to the normal token, which Apple refuses. An iPhone without a VoIP token now gets a normal "is calling you" alert. A VoIP token Apple reports gone is cleared, the row is kept.
- Android is unchanged: the call push is already a high-priority data push (`data.kind = call`, `id`, `from`, `name`, `video`); a stopped or unanswered call sends `missedCall` with the same id.
- API docs and Dart client regenerated. API type-check passes.
- The app side waits for the owner: `firebase_core`, `firebase_messaging`, `flutter_callkit_incoming`, the Firebase files and the Apple push key (NEXT-STEPS C1).
- Phone side (same day): `PushService` (registers the phone after sign-in: Android its FCM token, iPhone its Apple token and
  PushKit token; forgets it at sign-out), `OcRing` (the phone's own ringing screen, also from Android's background push
  handler), `CallService.rungFromPush / acceptRung / declineRung / endedOnPhone`, iPhone `AppDelegate` (PushKit → CallKit),
  Android Firebase plugin applied only when `google-services.json` exists, iOS minimum raised to 15 (Firebase).
  The call push carries the Accept / Decline words in the phone's language. Fixed: the stream's copy of a call the push
  already rang was answered "busy". 289 tests pass; iPhone simulator and Android debug builds pass. Not tried on a phone:
  needs the Firebase files, the Apple key and two real phones.
- Call tones (same day): `lib/services/call_tones.dart` plays a looping ringtone (with a buzz every 1.4 s) while a call
  rings on the app's own screen, and a ringback tone (440 + 480 Hz, 2 s on / 4 s off) while the other phone rings for
  my call; silence once answered or over, and none when the phone's own call screen rings (it has its own ringtone).
  The sounds are made for the app (`assets/sounds/`, synthesized, no outside files). The players leave the audio
  set-up to WebRTC. 290 tests pass; iPhone simulator build passes. Not heard on a phone.
- Motion on the home screen (same day): the main tabs are sliding pages (`OcSwipePages`: swipe between Chats,
  Updates, Groups and Calls, or tap the dock and the pages slide there; each tab keeps its place). The dock's picked
  pill grows smoothly, its label fades and slides in, its icon lands with a small spring (`OcDock.motion`, 360 ms).
  The filter chips (All · Unread · Groups · folders) have one green pill that slides to the picked chip, and the row
  scrolls to show it. All of it is instant with reduce motion. Frames checked halfway through each animation in a
  rendered test; not tried with a finger on a phone. 290 tests pass.
- Stories (same day): an unseen story's ring is the design's colour sweep (brand colour → #C2557D → #A9DDF7, from
  200°) turning once every 6 s, still with reduce motion; a seen one is a 1.5 px hairline in the same space
  (`OcAvatar`, so every story ring in the app). Settings → Privacy has a "Story privacy" row (`stories.privacy`)
  opening the same page as the + on My story. Ring drawn and checked in a rendered test; 291 tests pass.
- Story editor crop (same day): the photo's "Turn" button became "Crop" (`story-crop`), opening the chat editor's crop
  screen (free, square, 4:5, 16:9, turn left / right); the story keeps an `OcCrop` instead of quarter turns, draws the
  photo cropped with the shared painter (`OcCroppedPhoto`, from `oc_photo_canvas.dart`), and paints the result at
  the cropped size. Stickers, texts and lines stay where they are on the new shape. The unused `stories.rotate` text
  was removed. 291 tests pass. Not tried on screen.

## 2026-12-18 — UI review of the chat screens, first round of fixes
- Reviewed Chats, Updates, Groups, Calls, a 1:1 chat, a group chat, a channel, group info, search and Settings (drawn by `apps/mobile/test/tool/render_review_test.dart`, temporary; the simulator was busy).
- Server: pictures, videos and documents in private chats are now on unless the team turns them off (`ChatSettings.privateChats.pictures` default true; config reads `!== false`). A database that already saved "off" keeps it: tick it in the back office.
- Chats: channels no longer listed (they live in Updates); the Groups chip removed (Groups tab). Updates: My story lines up with the others; "Stories" and "Channels" share one heading style; "New channel" row (the group form, starting as a channel: `RoomFormView(channel: true)`).
- Tags: no "Channel"/"Partner" tags on rows or the chat header; the staff badge on messages says "Team".
- Chat header: plain icons (`OcIconButton(bare: true)`); the spoiler-shield button only while matches are on.
- Fixed fading: `OcPressable` fades without a tap, which made reply quotes and group / person pictures look washed out; they are no longer buttons when they do nothing.
- Dock shadow softened; search results as flat rows; filter chips always start at the left; Settings page titled "Settings"; theme row shows only the theme name; call rows read "time · direction · length".
- Texts: "room" → "group" in 30 app texts (EN + FR); new channel empty texts; search hint without "matches".
- Checks: API tsc 0, flutter analyze clean, 292 tests pass. Not seen on a device.
- New call screen (`lib/ui/views/new_call/`): "New call" row on the Calls tab opens my contacts (accepted private chats) by name with a search field; each row has voice and video buttons (`CallService.start`). Read from the phone, no waiting. Call-back buttons on the Calls tab are plain icons too. Texts `calls.new`, `calls.searchContacts`, `calls.noContacts` (EN + FR, seeded locally). 2 new tests; 294 pass.

## 2026-12-18: profile photo, About, @username, and group "members can message each other"

- **Server**:
  - `chat/username.ts` holds the rules, the "is it taken" check and the ready-made username.
  - Members get `username` (unique, checked in code) and `about` (140 characters).
  - Sign-up (`auth-name`) takes a username or makes one. `profile` saves both.
  - People search: a query starting with "@" looks up usernames; otherwise it matches the name or the username.
  - The seed gives a username to old accounts that have none.
  - Groups get `memberContact` (default off). It only changes when the app sends `contact`. `room-info` hides other members from non-admins when it is off, and returns `count` and `contact`.
- **App, profile and sign-up**:
  - Edit profile: Add or Change photo (sheet with library or camera, square crop with `PhotoCropView(square: true)`, then upload through `chat.uploadPhoto`), @username (with a shuffle button), About.
  - The @username and About are sent at once (`chat.saveHandle`), so a taken username shows under its field.
  - Sign-up: the username fills itself in from the name until the person types over it, plus a shuffle button. Optional About. Optional photo, uploaded right after the account is made.
  - Shared pieces: `ui/common/profile_photo.dart`, `OcUsernameField`, `OcPhotoCanvas.encode`, `OcTextField.prefix`, `OcValidators.username` / `suggestUsername`.
- **App, other screens**:
  - Person page shows the @username and About. Search shows @username under each person, and "@ana" counts the letters after the @.
  - Group form has the "Members can message each other" switch (off; groups only).
  - Group info shows the note and the real member count when members are kept apart.
  - In such a group chat, members can't open other members' profiles (admins and the team excepted).
- **Checks**: analyze clean, 301 tests pass (new: username/about/taken, ready-made username, sign-up follow/shuffle/bad username, group contact default, members-apart rules), API tsc 0, texts seeded locally (`profile.usernameShuffle` added).
- **Not verified on a phone**: picking and cropping a real photo, camera permission.

## 2026-12-18 (later): the four leftovers built

- **Tapping a quote jumps to the message it answers** (like WhatsApp):
  - Older pages load until the message is there (`ConversationViewModel.openQuote`). The list scrolls to it and lights it for a moment.
  - A message that is gone says so (`chat.quoteGone`).
- **"Forwarded" on forwarded videos and documents** (unencrypted chats):
  - The queued upload now sends `fwd=true`, and the server's `video` / `doc` mark the copy as forwarded.
  - The API description is updated.
- **Find channels / Find groups**:
  - New page `FindGroupsView(channels:)`, reached from the Updates and Groups tabs.
  - It lists the public groups and channels I'm not in, biggest first, searchable by name and description. A tap opens the group info, where I join.
  - My lists now hold only my own groups and channels: joined, invited, requested, or ones I run (`OcJoined`). Before, every public one I hadn't joined was on them too.
- **End-to-end encrypted stories** (any audience but "Everyone"):
  - **Posting:** the phone encrypts the photo or video, its small picture, the drawing on a video (new `overlayFile` on the server) and the text, colours and font, each with its own random key. The keys go to each viewer as a sealed inbox box (kind `story`, room `story:<id>`).
  - **Viewing:** the viewer's phone keeps the keys, downloads, checks and decrypts the files, and shows the story from its own copy. Files of ended stories are removed.
  - **Shared helper:** `OcMediaSource` shows a picture or video from the phone or the server; the story viewer and the chat use it.
  - **Limits:**
    - A story for "Everyone" stays unencrypted, like a channel.
    - A person on an old app, or one who becomes a contact after the story was posted, doesn't get the keys and doesn't see that story.
- **Checks**:
  - Analyze clean, 306 tests pass, API tsc 0, texts seeded locally.
  - New tests: quote jump, Find groups and my lists, forwarded document, encrypted story posted by one phone and opened by another, no keys = not shown, "Everyone" stays open. The story tests were updated for the encrypted form.
- **Not verified on a phone**: all of the above.

## 2026-12-18 (later): floating button on the home screen

- **Floating button** (`OcFab`, like WhatsApp's): brand colour, above the dock at the right, lined up with the dock's edge. Its icon turns when the tab changes. It does the tab's main action:
  - **Chats:** New chat.
  - **Updates:** a story from the camera.
  - **Groups:** New group (only for roles that may create).
  - **Calls:** New call.
- **New chat page** (`NewChatView`):
  - A search of my contacts by name or @username.
  - "New group" and "Find people by name or @username". The second opens the search page on People, with what was typed.
  - My contacts with their @username; a tap opens our chat.
- **Shared code:** the contact list moved to `ChatService.contacts` / `contactsMatching`, and New call uses it too. `SearchView(people:, text:)` can open on People.
- **Checks:** analyze clean, all tests pass (new: the button of each tab, New chat search and open, search opened on People). Home and New chat were drawn and checked.
- **Open question for the owner:** the "+" in the Chats header (new group) now duplicates the button.

## 2026-12-18 (later): new people by @username only

- **Server:** `people` matches usernames only ("@ana" or "ana", letters, digits and _), never names.
- **App search:**
  - A name finds only my chats and contacts, on the phone. A name with spaces or accents is not sent to the server; People says "To find someone new, type their @username…".
  - "No one with that @username" when a username finds nobody.
- **Texts:** "Find people by @username" and "Search chats, messages or @username", in English and French, seeded.
- **Themes:** every new screen takes its colours from the theme; only the button's shadow is a fixed soft black.
- **Checks:** analyze clean, all tests pass (new test: a name isn't sent, a username is).

## 2026-12-18 — "+" removed, photo download pill, message menu closes on any outside tap
- Home Chats header: the "+" (New group) is gone; the floating button's New chat page already offers New group.
- Photos in chats: an encrypted photo is no longer fetched in the background. Until opened it shows the thumbnail with a
  download pill (↓ + size, e.g. "1.2 MB"); tapping downloads it with a spinner, a failure shows "Couldn’t download it.
  Tap to try again." (`media.err.download`). Sealed photos now carry their size. Forward and Saved handle sealed photos.
- Long-press menu (`oc_message_menu.dart`): the scrolling column covered the screen and swallowed taps, so tapping
  outside did nothing. Now any tap outside the reaction and action cards closes it, the lifted message included; a tap
  on a card's own padding does nothing. Same for the chat-row menu. Test added in `test/widgets/message_menu_test.dart`.
- Gestures checked: long-press menu, double-tap fire reaction, swipe right to reply, tap photo / video / document,
  tap quote to jump. Tests: 310 pass, analyzer clean. Not tried on a device yet.


## 2026-12-19 — long-press lift motion, quote spans the bubble
- Lift (`oc_message_menu.dart` `_Lift`): the message is now placed when painted (no blank first frame), rises a little
  (up to 3.5%) on the way, and opens in 320 ms / closes in 260 ms. `showOcMenu` answers only once the closing animation
  has finished, so the list shows the original again exactly when the copy lands (before, both were on screen for a moment).
- Bubble (`oc_bubble.dart`): new private `_FillColumn` / `_Fill` layout; the quoted message stretches to the bubble's
  full width (as in other chat apps). Not IntrinsicWidth: the voice waveform's LayoutBuilder can't report a width.
- Tests: answer after landing, quote width (`test/widgets/message_menu_test.dart`). 312 pass, analyzer clean.
- Seen: the reactions still offer ⚽ ('goal') from the football days; asked the owner what to put instead.

## 2026-12-19 — reactions: ❤️ in place of ⚽, eight in all, animated
- Reactions offered (server `REACTIONS` in `chat/service.ts` + `REACTION_KEYS` in `api-docs/schemas.ts`, app
  `ChatService.reactions`): ❤️ love · 👍 like · 😂 laugh · 😮 wow · 😢 sad · 🙏 pray · 🔥 fire · 👏 clap. 'goal' (⚽) is
  no longer offered but still accepted and shown (`ChatService.reactionEmoji`), so old ones show and can be taken back.
  Double-tap now gives ❤️ (was 🔥). Screen readers say the word (`react.<key>`, new: love, like, sad, pray, EN + FR).
- Motion: in the menu the reactions pop in one after another and swell under the finger (light haptic); under a
  message a reaction that arrives pops in and a count that changes bounces (not when scrolling back to it); reacting
  (double-tap or menu) sends a big emoji springing out of the bubble (`OcReactionBurst`). All off with reduced motion.
- API docs + Dart client regenerated; seeded locally. Tests: 312 pass, analyzer clean. Not tried on a device yet.

## 2026-12-19 — animated reaction emoji (Lottie)
- Owner added `lottie` (^3.3.3). Google's Noto Animated Emoji (CC BY 4.0) for the 8 reactions in
  `apps/mobile/assets/emoji/<key>.json` (~400 KB, from fonts.gstatic.com/s/e/notoemoji/latest/<codepoint>/lottie.json).
- Shared `OcEmoji` (`widgets/common/oc_emoji.dart`): still / once / loop (3 times, then rests); the plain emoji while
  loading, for a key with no animation (old ⚽) and with reduced motion.
- Used in the menu (loop while open; keys `react-<key>`), the chips under a message (play once when one arrives or
  changes, still when scrolling back) and the burst. Credit line at the bottom of Account (`app.credits.emoji`, EN + FR).
- Tests: 312 pass, analyzer clean. Seen in drawings; not tried on a device yet.

## 2026-12-20 — calls: the screen goes dark at the ear, stays awake in video
- New `services/call_screen.dart` (`OcCallScreen`, channel `talkbie/call_screen`); native code in `MainActivity.kt`
  (PROXIMITY_SCREEN_OFF_WAKE_LOCK, let go with WAIT_FOR_NO_PROXIMITY; FLAG_KEEP_SCREEN_ON; WAKE_LOCK permission) and
  `AppDelegate.swift` (isProximityMonitoringEnabled, isIdleTimerDisabled). No new package.
- `CallService`: ear sensor on while my call rings/connects or we talk, in the earpiece, without my camera; off on the
  speaker, with the camera, while a call rings for me, and when it ends. Video call: screen kept awake until the end.
- Already there: mute, speaker, camera on/off, front/back camera, earpiece for voice / speaker for video.
- Not done (asked the owner): screen sharing (iPhone needs a Broadcast Upload Extension target, Android a
  media-projection foreground service), choosing Bluetooth / earpiece / speaker, switching a voice call to video, PiP.
- Tests 313 pass; Android Kotlin and the iOS simulator build compile. Not tried on a device yet.

## 2026-12-20 — calls: Bluetooth / headset choice, screen sharing, voice → video, picture in picture
- Audio: `OcCallEngine.outputs()` / `route()` (Android: flutter_webrtc audiooutputs; iPhone: a headset is chosen through
  its microphone, earpiece / speaker always there); headset changes heard (`ondevicechange`). `CallService`: `outputs`,
  `audioChoice`, `chooseAudio`; a headset that comes takes the sound, the one in use that goes gives it back (earpiece,
  or speaker in video). The audio button is the speaker switch until a headset is there, then a bottom sheet (Phone /
  Speaker / Headphones / "AirPods Pro", "In use"). Ear sensor only with the earpiece.
- Notes between the phones: a negotiated WebRTC data channel (`notes`, id 0): {cam}, {share}. Their camera off shows
  their picture + "Camera off"; their shared screen is shown whole (contain) with "Ana is sharing their screen".
- Screen sharing (`toggleShare`, button "Share"): Android asks (MediaProjection), then `ScreenShareService.kt`
  (foreground service, type mediaProjection, notice "TalkBie is sharing your screen"; answers once it runs, Android 14);
  iPhone: new Broadcast Upload Extension target **TalkBieScreen** (`ios/TalkBieScreen/SampleHandler.swift`, App Group
  `group.com.talkbie.app`, JPEG frames over the socket flutter_webrtc listens on; Info.plist RTCAppGroupIdentifier /
  RTCScreenSharingExtension). The phone's own Stop ends it (Darwin note → `shareStopped`). Replaces the camera track
  (no new offer) or adds a track with a new offer (voice call).
- Voice → video (`turnOnVideo`, button "Video"): camera added, offer with kind video (server already stored it); the
  other phone sees the picture and "Ana turned on their camera · Not now / Turn on mine". Sound moves to the speaker.
- Flip moved onto my own picture. Picture in picture: Android (`supportsPictureInPicture`, auto-enter on 12+,
  onUserLeaveHint before; the call screen shows only the picture while `small`); iPhone 15+ `ios/Runner/CallPip.swift`
  (AVPictureInPictureVideoCallViewController, their WebRTC track drawn into AVSampleBufferDisplayLayer, I420 → NV12).
- Texts calls.audio*, share*, sharing*, theyShare, video*, notNow, theirCameraOff (EN + FR), seeded locally.
- Tests 319 pass; Android Kotlin and the iOS simulator build compile. **Not tried on devices** (Bluetooth, sharing,
  picture in picture need real phones). Owner: open Xcode once with the team so App Groups get registered for both
  com.talkbie.app and com.talkbie.app.TalkBieScreen (automatic signing).

## 2026-12-20 — Play bundle: upload key found, sign-in link (App Links) pointed at the real site
- `tool/build_play_bundle.sh` now finds the upload key by itself (TALKBIE_ANDROID_KEY_PROPERTIES, else
  `~/.talkbie/android-upload/key.properties` where create_upload_key.sh writes it, else android/key.properties) and
  exports it for Gradle.
- Play Console "Deep links" showed the domain `localhost` (5 failed checks): the manifest's sign-in link host defaulted
  to localhost. `android/gradle.properties` now sets `ocSiteHost=avitburundi.com`.
- Owner: put the Play app signing SHA-256 in the server's web.env `ANDROID_CERT_SHA256` (done; the live
  assetlinks.json lists com.talkbie.app), version raised to 1.0.1+2. Next: build, upload, check Deep links on version 2.

## 2026-12-23 — call lines in the chat, screen sharing screens, database first
- Calls in the private chat: the server already wrote a line per call (`call` on the message); the app drew an empty
  bubble. Now `OcCallLine` (oc_message_parts.dart): "Voice call · 3:12", "Missed video call · Tap to call back" (red),
  "No answer", "Cancelled", "Declined", arrow out/in; a tap calls back the same way; the long-press menu only offers
  Delete for me. The chat list says "Video call · 12:34" / "Missed voice call". Texts calls.tapToCallBack,
  calls.cancelled, calls.youDeclined (EN + FR, seeded locally).
- Screen sharing screens redone (call_view.dart): their screen shared now gets the whole middle on black (name and time
  above, buttons below, nothing drawn over it; pinch to zoom), my camera small in its corner, my Share button off
  meanwhile. My screen shared: a frosted card "You're sharing your screen · Ben sees everything on your screen,
  notifications too" with a red Stop sharing (texts calls.shareStopLong, calls.shareSees). Shade over a bright camera
  so the words stay readable. The five buttons share the width equally and their names wrap (French).
- Database first (ChatService): a message from the stream is stored, then the screen reads it back from the phone
  (`OcDatabase.messageChanges` → `_storedChanged` → `_reload`). Same for sync pulls, older pages, groups, help chats,
  the first `hello` of this account, delete for me / for everyone. A sent message, once confirmed, is stored under the
  server's room id (`OcRoomIds.stored`). Lists are written before the screen is told (one write per burst).
  New test: a change written straight into the database shows by itself; a deletion there removes it.
- 324 tests pass, analyzer clean, API tsc 0. Pictures drawn from the real screens; **not tried on phones**.

## 2026-12-24 — person page redesigned (WhatsApp style)

- The owner found the person page messy and the separate "security code" confusing. They chose the WhatsApp layout.
- `person_view.dart` now shows, top to bottom:
  - big photo, name, @username, last seen;
  - for someone you chat with, four buttons: Message, Voice, Video, Search (Search opens the chat with search open);
  - the About card;
  - a Media strip: the newest 4 photos and videos of the chat, with the count; a tap opens the chat at that message;
  - a settings card: Mute notifications (a switch, same setting as in the chat), and Encryption: "Messages and calls are end-to-end encrypted. Tap to verify." The tap opens the security code, as in WhatsApp. The row is hidden when no keys are known;
  - Block.
- `person_viewmodel.dart`: `chatting`, `canCall`, `voiceCall`, `videoCall`, `searchChat`, `media`, `openMedia`, `muted`, `setMuted`.
- `OcListRow` has `subtitleLines` (default 1).
- Texts: person.voice/video/search/media, e2ee.title/tapToVerify/verifiedLine (EN + FR), seeded locally. On the server, run `pnpm seed --force-strings`.
- Test: people_test "someone I chat with…". 323 tests pass, analyzer clean.

## 2026-12-24 — dock: one pill that travels and stretches

- The owner found that the dock's pill jumped. The cause: every item had its own pill, which faded in and out where it stood, and the label popped in and out.
- `oc_dock.dart` is now a StatefulWidget with one AnimationController (360 ms, the same time as the pages sliding):
  - one pill (key `dock-pill`) travels from the old item to the new one. Its front edge leads (ease-in-out, first 65 %) and its back edge follows (from 20 %), so it stretches on the way and settles;
  - the old item closes while the new one opens, from the same value; their widths and the space between items are worked out each frame, so nothing jumps;
  - an icon turns light only where the pill is under it, including items the pill passes over. A label shows only once the pill is under it;
  - a change in the middle of a run starts from where things are; with reduce motion the change is at once; right-to-left is handled.
- Test: theme_test "dock…" checks the pill passes through the middle, stretches, and only moves toward its target. 323 tests pass, analyzer clean.
- Same day: the pill follows the finger when the home pages are swiped.
  - `OcSwipePages` takes `position` (a `ValueNotifier<double?>`, owned by `ChatListViewModel.swipe`) and writes the page as a number while a finger moves it, and while the pages settle after a swipe. It writes nothing while the pages slide after a dock tap.
  - `OcDock` takes `swipe`. Between pages a and a+1 the pill is drawn f of the way, stretched (the same lead / lag edges), with the two items opening and closing. Dragging back moves it back.
  - When the index changes in the middle of a swipe, the dock does not start its own run. A dock tap still uses its own run.
  - Test: theme_test "dock follows the finger…". 324 tests pass.
  - A jump made during a build (reduce motion) tells the dock after the frame (otherwise Flutter throws 'markNeedsBuild during build').

## 2026-12-24 — dock hugs its items; "what to make" sheets are grids

- Dock: the items no longer spread over the whole width (big gaps). The dock hugs them with 6 between items (`OcDock.gap`) and sits in the middle; it uses less space only when a long translation needs the room. Tests check the pill against the icons.
- Sheets: `showOcMenu` / `MenuService.show` take `grid: true`.
  - The actions become tiles (a 64 soft rounded square in the brand colour, the label under it, up to 4 a row; 5–6 make rows of 3). They arrive one after another (`OcArrive`).
  - An action with `aside: true` is a row with a chevron under a line ("Story privacy").
- Used for the "what to make / where from" sheets: New story, attach in a chat (library, camera, record video, video, document), and profile photo (library / camera).
- Lists of settings with a check (who sees, auto-download, audio output) and the actions on a chat, message or member stay rows, as in WhatsApp.
- `FakeMenus.grids` records it. stories_test checks the tiles. 324 tests pass.
- Same day, following the reference-grade-mobile-ui skill: the grid tiles had a green square behind the icon (the skill forbids coloured tiles behind icons).
  - Each tile is now one neutral card (`soft`, radius 20) with a bare 26 outline icon in the brand colour and a 13/500 label under it; the whole card is the button.
  - The cards of a row are the same height (IntrinsicHeight); checked with long French labels.
  - The sheet title is 18/600 (was 700).

## 2026-12-24 — home tabs finished (cards, empty states), real emails

- Home tabs (reference-grade-mobile-ui review): the lists floated on the page and the empty states were one bold sentence.
  - New shared `OcCardGroup` (rows on one white card, a hairline between them).
  - `OcEmptyState(ghost: true)` shows 3 faded rows (the shape of the list to come) above a title and one quiet line.
  - Updates: "My story" is a card row with a hint when nobody else has a story; New / Find channels are on a card with chevrons.
  - Groups: New / Find groups on a card; empty: faded rows + "No groups yet" + "Find a group to join, or start your own."
  - Calls: New call on a card; empty: faded call rows + "No calls yet" + line. Chats is unchanged.
  - Texts home.groupsEmptyTitle/Text, home.callsEmptyTitle/Text, stories.addHint (EN + FR). chat_list_screens_test updated. 324 tests pass.
- Emails: every email was plain text. New `apps/api/src/chat/mail-template.ts` `mailHtml()`.
  - The look: the logo and "TalkBie" ("Bie" green) on sand, a white card with the title, the text, the code in big spaced digits, one green button, quiet lines under a hairline, a footer. Tables and inline styles, so Gmail and Outlook show it the same.
  - The logo is attached inline (cid) from `mail-logo.ts`: the app mark coloured green, kept as base64 so it never depends on the server's folder.
  - Used for the sign-in code (with the "Sign in on this phone" button when there is a link), the new sign-in, the two-step reset, and the back office test email. The plain text stays as the alternative.
  - Texts auth.mail.codeTitle, codeIntro, button, buttonHint, expires, notYou, newDeviceTitle, footer (EN + FR), seeded locally. On the server: `pnpm seed --force-strings`.

## 2026-12-27 — Chats come from the phone first (iPhone SQLCipher fix), complete list at start, fewer toasts

- **Root cause of "Connecting…" with an empty list on iPhone:** Firebase Messaging links the system SQLite (`-l"sqlite3"`), whose
  symbols shadowed SQLCipher's. `PRAGMA cipher_version` came back empty, so `OcDatabase._open()` fell back to a database in
  memory: nothing was kept between starts and every start waited for the server, filling the list one piece at a time.
  Fixed in `apps/mobile/ios/Podfile` `post_install` (drops `-l"sqlite3"` from the Pods xcconfigs); the generated xcconfigs
  are fixed too. Needs `pod install` (flutter run does it) and a reinstall; then `oddsclub-chat.sqlite` appears in the app folder.
- **WhatsApp-style start:** `StartService` waits (at most 2 s) for `ChatService.keptLoaded`, the phone copy read from the
  database, before the first screen. `ChatService.listReady` is true once the first hello (kept or fresh) has its messages
  stored and read back; the chat list shows its rows only then, so it never fills row by row.
- Before that (first start on a new phone only): still text "Getting your chats…" (`app.loadingChats`, EN/FR) and still
  placeholder rows, no motion.
- **Toasts removed** after actions whose result is already on the screen: chat request sent (`pm.sent`), request
  cancelled/accepted/declined/withdrawn, unblocked/blocked, deleted for me. Errors still show; copied, saved, forwarded,
  archived and recording limits are kept for now.
- Tests: new `chat_service_test` case (complete list; phone copy before the server); `folders_test` waits for `settled()`.
  325 passed, analyzer clean, API tsc clean, strings seeded locally.

## 2026-12-27 (2) — A message's date never changes, 1-hour edit limit, bigger text

- **Cause:** edits and reactions already kept the date. A message that waited in the send queue (no network) got the server's
  arrival time as its date when it finally went: it jumped from 18:14 to later and to the bottom, as if new.
- **Fix:** the app sends `sentAt` (when it was written) with every message kind; the server stores it (`chat-messages.sentAt`;
  ignored when over 5 min ahead or over 30 days old) and returns it. `ChatService.timeOf(m)`: mine = `sentAt`, others' = `ts`
  (arrival). Times, day lines and order on screen use `timeOf`; unread, ticks, history pages and the edit limit use `ts`.
- `ChatMessages.beforeChange` (`keepDates`): no update can change `createdAt` or `sentAt`, the /cms editor included.
  `toWire` no longer falls back to "now" for a missing date (it reads it from the id).
- **Editing:** 1 hour instead of 48, on the server (`EDIT_WINDOW_MS`) and in the app (`editWindow`); texts EN/FR changed.
- **Text sizes:** message 16.5 → 18, body 15 → 16.5, meta 13.5 → 14.5, label 12 → 13, heading 18 → 19, button 16 → 17, and the
  sizes set in views to match. Appearance → text size goes to 160% (was 130%).
- API client and docs generated again (`pnpm api:docs`). 327 app tests pass, analyzer and API tsc clean, no breaking API
  change; server rules checked against the local database.
- Known: `test/tool/render_store_test.dart` stops at the settings picture (it taps a dock tab that no longer exists).
- **Locked everywhere (owner: nothing may move a message):** server writes audited (every update of `chat-messages` passes
  `keepDates`; no direct database write touches the dates). On the phone, `keepDates` (`oc_repositories.dart`) keeps the dates
  first stored whatever a later copy says, in `MessageRepository.put` and `ChatService._putMessage`. A reaction no longer moves
  its chat up the list (the preview still shows it). Tests: later copies with other dates, a reaction and the list order.

## 2026-12-27 (3): chat backup and restore
- **Server:** `backup-put` checked and stored the new file only after deleting the old one, so a failed upload lost the
  backup. Now the checksum comes first and the record is replaced in place; when storing fails it is put back. Checked on
  the local database and over HTTP (damaged file, storage down, 15 MB up and down, no token / someone else: refused).
- **nginx:** everything was limited to 12 MB, also videos (64 MB) and documents (50 MB). Those uploads and backups now
  have 100 MB (`deploy/vps/nginx-oddsclub.conf`). The live server needs the new file.
- **App:** `BackupService`, `OcBackupKey` / `OcBackupFile`, `BackupRepository`; Settings → Chat backup, its password, and
  Restore (after sign-in, or when the app was installed again). Backs up by itself once a day and before signing out;
  signing out without an up-to-date backup asks first. Contents and format: CHAT-MOBILE-API §8.15.
- `OcHttpTransport`: uploads get more time with their size (all had 20 s, so a big video on a slow network failed);
  `getFile` downloads my own files with the sign-in, from the API's address only.
- After a restore, the phone's own search finds old private messages once their chat has been scrolled back to them.
- New screens don't move (no-motion rule). Not tried on a real phone.

## 2026-12-27 (4): small daily features

- **Drafts, mark as unread, clear chat** live on this phone only: `RoomMarksService` (rows in `KeyValues`), wiped at
  sign-out, inside the backup. Clear chat remembers the time it was cleared to, so the server's copies don't come
  back (hello, sync, history); saved messages stay and the chat keeps its place in the list.
- **Pinned messages** (server `pin-message`, `pins`; field `pinnedAt`): at most 3 a chat, a 4th replaces the oldest;
  bar under the header, a pin by the time. Checked against the local database: rights, limit, dates unchanged.
- **Select several** (≤ 30): delete, copy, forward (`forward` takes `ids`). Back closes the selection first.
- **Voice speed** 1 / 1.5 / 2, remembered. **Link previews** while writing and in the bubble; sealed chats carry them
  inside the envelope. Members may not send links (site rule), so only the team's messages have them.
- **Fixed on the way:** a reaction or pin on an old message the phone doesn't hold was stored alone, and scrolling back
  then skipped the messages in between. Four buttons asked for texts that don't exist (`app.close`, `app.retry`,
  `chat.more`, `chat.send`); `test/unit/texts_exist_test.dart` now checks every key against the server's list.
- Tests: `daily_features_test.dart`, plus cases in `voice_view_test` and `e2ee_test`. Not tried on a real phone.

## 2026-12-27 (5): reply bar, quotes and link cards like WhatsApp

- **Reply bar and quote** share one widget (`OcReplyQuote`): stripe, name, icon + text, the message's own picture at the
  edge. `OcComposerTop` puts it (or a link's card) over the message box with ✕; `OcReplyBar` is gone. A quote of a
  video or document no longer says "not available". Sealed answers carry their `quote` in the envelope.
- **Link card** (`OcLinkCard`): a wide picture across the bubble, a small one at the start, compact while writing. The
  picture's size comes with it (`w`, `h`), so nothing jumps.
- **Server previews**: tried on real pages, none had a picture on a slow line and YouTube gave nothing. Now: gzip / br,
  reading stops at `</head`, up to 1.5 MB, the picture has its own 6 s and is up to 640 px. Sending takes the preview
  from the cache and no longer counts against the 20 a minute.
- Not tried on a real phone.

## 2026-12-27 (6): links in private chats (owner's decision)

- Members may send links once a private chat is accepted; not in the note of a request, the help chat, groups or the
  lounge. Server `src/chat/links.ts`, phone `lib/utils/links.dart`, same examples in `test/fixtures/link_rules.json`.
- A link's own numbers no longer count as a phone number; phone numbers, e-mails, scams and blocked words still do.
- Links in a message are underlined and open on a tap, with or without `https://`. A preview card shows only when its
  address is in the text. A sealed message with a link can't be forwarded to a group.
- `rule.links` now says "Links can only be sent in private chats." (EN + FR).

## 2026-12-27 (7): who sees my last seen, and read receipts

- **Settings → Privacy → Last seen and read receipts** (`LastSeenView`): Everyone / People I chat with / Nobody, and a
  switch for read receipts. Shown at once, waits in the send queue while offline (`ChatService.setPrivacy`).
- **The rule is on the server** (`src/chat/seen.ts`, `privacy.ts`, `hub.ts`): it works both ways, and hidden people are
  not sent at all. Before, everyone connected got everyone's online state, also people who had blocked each other;
  blocked people no longer see each other. The team sees everyone.
- **Read receipts** off on either side: `read` in a private chat becomes `delivered`. Groups always show who has read.
- Checked against a local server with 4 temporary members (removed after); 373 app tests. Not tried on a real phone.
- Next: app lock, which needs the `local_auth` package.

## 2026-12-28: app lock (all but the phone's own check)

- `AppLockService`: on / off after the phone's check, locks as soon as I leave / after 1, 15 or 60 minutes, and always at
  a new start. Kept in the keychain, forgotten on sign-out. `OcLockGate` (`MaterialApp.builder`) lies over every screen;
  what's under it stays as it was but can't be touched or read by a screen reader.
- A call screen goes through the lock, a chat opened over it does not. Our own pickers (photos, camera, files) don't lock
  for 2 minutes. A phone that lost its screen lock turns app lock off, so nobody is shut out.
- Found by a test: Android says `hidden` again on the way back from its passcode page; that must not count as leaving.
- **Not working yet:** `local_auth` is not installed in apps/mobile (pubspec.yaml unchanged since 20 December), so
  `PhoneLockService` is a stand-in and the row in Settings is hidden. See NEXT-STEPS C4d for what's left.
- 383 app tests. Not tried on a phone.

## 2026-12-28 (2): app lock finished

- `local_auth` 3.0.2 added (the owner approved Claude running `flutter pub add` this once). `PhoneLockService` asks with it;
  `OcFeatures.appLock` is on, so Settings → Privacy → App lock shows.
- "No screen lock on this phone" is checked twice before it turns the lock off; any other error keeps it locked.
- Android: `MainActivity` is a `FlutterFragmentActivity`, AppCompat themes, `USE_BIOMETRIC`. Chats are hidden in the recent
  apps: `setRecentsScreenshotEnabled` on Android 13+, `FLAG_SECURE` only while leaving on older ones.
- iPhone: `NSFaceIDUsageDescription`; `Podfile.lock` has `local_auth_darwin`.
- Both debug builds pass (Android APK, iPhone simulator). Face ID and fingerprint were not tried on a phone.

## 2026-12-28 (3): disappearing messages and view-once photos

- **Server** (`src/chat/timers.ts`): `chat-timer` (off, 24 hours, 7 days, 90 days) and `once-open`; a sweep every minute
  really erases what is due (our "delete" only hides). Fields `expiresAt`, `note`, `once…` on messages, `timer` on
  chat-requests and chat-rooms. 44 checks on the local database, among them three phones opening one photo at the same time.
- **Phone**: `ExpiryService` erases a message at its time, offline too: the message, what the sealed one said, its file,
  copies opened in other apps, the kept `hello` and pins. `secure_delete` is on. A backup carries the time, so an old one
  can't bring a message back.
- **View once**: a switch in the photo page's caption field, only in encrypted chats and for one photo. Never sent plain. The
  sender keeps neither the photo nor its key; the receiver has it in memory only, and the key goes once it is opened.
  Android forbids screenshots and recordings on that page (`MainActivity`, `secure`); an iPhone can't.
- Deleting a message (for me or for everyone) now also deletes its opened text and file on this phone.
- Found by a test: opening a photo waited for itself and never finished.
- Limits: a quote may keep the words of a message that disappeared; older app versions show a line instead; call lines stay.
- 393 app tests. The Android code compiles; no full build and not tried on a real phone.

## 2026-12-28 (4): reply from a notification

- **Fixed first, a privacy fault:** a private message still waiting to be sent when the app was closed went out **unencrypted** at
  the next start (the queue ran from the kept chats before `E2eeService` had started); in an encrypted group it failed for
  good. `E2eeService` now starts from the kept `hello` too, and `_wantsSeal` makes a message wait when encryption has not
  started. A test showed the plain message before the fix.
- **Server**: `push.ts` works out who may answer (`posterUids`, the `canPost` rule); `push-native.ts` sends `category: message` to
  iPhones and data only to Android phones that subscribed with `draws`. 10 checks on the local database.
- **Android** (`Notices.kt`): draws one notification per chat with its last messages and a Reply button. For a reply while the app
  is closed, the whole app starts without its screen (`AppEngine`), and `MainActivity` shows that same copy when opened:
  never two at once, as both would use the encryption keys.
- **iPhone** (`Notices.swift`, `AppDelegate`): the Reply button, taps, and "Not sent".
- **App** (`NoticeService`): a reply goes through the send queue with a fixed `opId`, so it is sent once. No live stream and no
  app-lock question until the app is really opened. A tap opens the chat (it did not before); reading a chat removes its
  notification.
- On a locked phone the owner must unlock it to reply (Android 12+, iPhone).
- 405 app tests. The Android code compiles and the iPhone code type-checks; no full build, and no real notification was
  tried: the Firebase files and the Apple key are not there.

## 2026-12-28 (5): sharing into TalkBie from other apps

- **What**: TalkBie is in the phone's share menu for a link, a text, photos, videos and documents (up to 10 files). The **Send to**
  page opens (`ShareView`): what is shared, a message with it, up to 5 chats. One chat: it opens. Several: back to the list.
- **App**: `ShareService` (channel `talkbie/share`: `take`, `files`, `done`, `words`). Nobody signed in: it waits. Forward and Send to use
  one chat picker (`OcChatPicks`, `OcChatPicker`), and the rule for who may attach is in one place (`ChatService.canAttach`).
- **Android** (`Shares.kt`): `ShareActivity` shows nothing and passes it to the app, because Android opens a share inside the other app's
  window and a second copy of TalkBie would use the same encryption keys. It takes only what the other app offers: never a file
  path, never TalkBie's own files. The manifest lists the document types the server takes.
- **iPhone**: a new target, `TalkBieShare` (`ShareViewController.swift`), copies what is shared into the App Group folder and opens the app
  (`talkbie://share`); `Shares.swift` takes it. If iOS refuses to open the app, the page says to open TalkBie.
- Photos are drawn again at 2048 px at most, so the place where they were taken doesn't go with them.
- **Fixed on the way**: what goes to several chats, and albums sent from a chat, is now all in the send queue before the first
  upload starts (`hold`, `sendHeld`). Before, closing the app during the first upload lost the rest.
- 14 new tests (419 in all). The Android code compiles, the iPhone extension builds alone and the iPhone app code type-checks. No full build, and
  no share was tried on a phone.
- **Owner**: open Xcode once so it registers `com.talkbie.app.TalkBieShare` and its App Group for signing.

### 2026-12-28 (6) — polls
- **What**: + in a chat → Poll: a question, 2 to 12 answers, one answer or several. Tap an answer to vote, tap again to change or take it
  back; "See votes" names who chose what. API §8.19.
- **Server** (`src/chat/polls.ts`): a poll is a message whose `text` is the question. Each vote is written alone in the database, so votes made
  at the same moment all count, and a normal save of the message can't overwrite them (`keepDates`).
- **Encrypted chats**: the question, the answers and the votes are sealed; the server knows who voted, not for what.
- **App**: `OcPoll`, `OcPollCard`, `OcPollVotes` (on the line of the time: `OcBubble.foot`), `PollNewView`, `PollVotesView`. A vote shows at once
  and waits in the send queue without a network.
- 34 checks on the local database (39 people voting at once among them), 11 new app tests (430 in all). No full build; not tried on a phone.

### 2026-12-28 (7) — send a location or a contact
- **Location**: + in a chat → Location. The phone finds where it is once, names the street (it can be changed), and Send puts a card in the chat; a
  tap opens the phone's maps. Never live, never in the background. Not in the lounge, match rooms, help chat, or a group that people who
  haven't joined can read.
- **Contact**: + → Contact: me or someone I chat with, on TalkBie. Never a phone number (the chat rules refuse those).
- **Server** (`src/chat/cards.ts`): kept encrypted in the database (`card`); in end-to-end encrypted chats the server doesn't see it. API §8.20.
- **App**: `OcPlace`, `PlaceService` (channel `talkbie/place`: `Places.kt`, `Places.swift`), `OcPlaceCard`, `OcContactCard`. No new package and no map
  key: the street's name comes from the phone's own service (Google's or Apple's), which gets the position. No map picture, for that reason too.
  The iPhone permission is asked by our own code, because the plugin's also contains "always".
- **Shared**: New call and Send a contact use one list (`OcContacts`, `OcContactList`); `OcBubbleAction` is the line under every card.
- **Fixed on the way**: a group's own blocked words were only checked when the message had a text.
- 27 checks on the local database; 14 new app tests (444 in all). `Places.kt` compiles and `Places.swift` type-checks, each on its own. No full build (the
  Mac's disk is full); not tried on a phone.
- **Owner**: add location to the Play data safety form, Apple's privacy answers and the privacy policy before the next release.

### 2026-12-28 (8) — storage used per chat
- **Data and storage** (Settings): the size the app takes on the phone and what makes it up, the chats by size, temporary files with Clear. A
  chat opens its own page: photos, videos, documents, voice messages (each with a tick), its messages, and **Free up**.
- **What Free up does**: the picked files leave this phone only; the messages stay. A freed file waits for a tap to come back (also after a
  restart, and even when photos load by themselves), otherwise opening the chat would download it all again. Rows `freed` of `E2eeStore`.
- **Never removed**: files of saved messages, and files the server already deleted (Chat settings: delete media after N days), because this
  phone may hold the last copy. The page says how much stays. In a chat I left, the dialog says that they can't be downloaded again.
- **What is counted**: opened files of encrypted chats, copies made to open a video or document, the messages, files waiting to be sent. Photos of
  the lounge, match rooms and other chats that aren't encrypted are never kept on the phone.
- **Code**: `SpaceService` (measure, free, clear), `SpaceRepository`, `OcPhoneSpace`/`OcRoomSpace`, `OcSpaceLabels`, `OcShareBar`, `RoomSpaceView`. No server
  change besides texts (`app.data.*`), no new package.
- **Fixed on the way (privacy)**: signing out, or another member signing in on the same phone, emptied the database but left the opened photos,
  videos, documents and stories in the app's folder. They are deleted now (`ExpiryService.forgetFiles`).
- **Fixed on the way**: Clear chat left the chat's files on the phone; they go too (not those of saved messages). Sizes over 1024 MB show in GB.
- 7 new app tests (451 in all). Not tried on a phone.

### 2026-12-29 — group calls
- **What**: the phone and camera buttons in a group's header start a call (after a question, because it rings everybody). Others see Decline / Join, or an
  "Ongoing call" bar with Join in the chat. A tile for each person: camera or photo, muted, connecting, poor connection, a green frame around who talks.
  Up to 8 people and 4 cameras. The Calls tab lists group calls too. API §8.21.
- **How**: every phone is linked to every other one (WebRTC), encrypted from phone to phone; no media server. That is why 8 is the limit: a
  bigger call needs one.
- **Server** (`src/chat/group-calls.ts`, collection `group-calls`): every change is one atomic step in the database, so two people starting at once share one
  call and a ninth can't slip in. A silent phone is taken out after 60 s. Leaving or being removed from the group leaves the call.
- **App**: `GroupCallService`, `OcGroupEngine`, `GroupCallView`, `OcLiveCallBar`. Shared with one-to-one calls: `OcPeerLink`, `OcCallAudio`, `OcCallButton`,
  `OcSoundButton`. No new package, no change in the native projects.
- **Fixed on the way**: my own picture without a photo showed "YO" (from "You") in saved messages and on a poll's votes page (`ChatService.avatarName`).
- **Fixed on the way**: a reply from a notification that starts the app could say "sent" while the start-up sync was still sending it, so a
  refusal didn't show. `SyncService` now gives both the same answer (one send, `_inFlight`).
- About 36 checks on the local database; 17 new app tests (468 in all). The WebRTC steps were tried between two browser tabs, not on phones. No full build.
- **Known limit, older than this**: on Android nothing keeps the microphone on in the background, so the others may stop hearing you after you leave
  the app during a call (NEXT-STEPS C4l). Fixed the same day, see below.

### 2026-12-29 — bigger, heavier text; motion in the photo editors
- **Text** (owner: "like WhatsApp"): new scale in `OcType` (design doc §4.4), used by every screen; about 100 places that had their own size or weight now use it.
  The fonts are declared in `pubspec.yaml` as one family with all weights. Before, a bold name was drawn with medium letters.
  Compared with the fonts Android and iPhone use (Roboto, SF), not with WhatsApp itself.
- **Large text**: 44 screens drawn at 402 × 874, and at 320 × 640 with text at 130% and 160%: nothing overflows. Badges grow with the text, long settings titles wrap, the
  dock's label stops growing at 125%.
- **Motion** (owner's exception to "no motion", photo editor only): `oc_edit_motion.dart`: `OcSwap` (trays, colours, buttons come and go), `OcPlop` (texts and
  stickers pop in, shrink away), `OcCropZoom` (closes in on the cropped part). The bars fade while a finger draws or drags. Crop page: the frame glides to a
  new shape, the picture turns, the thirds brighten under a finger. The story editor uses the same pieces. The crop page is also the profile photo's.
- **What is saved is exact**: `still` ends every movement before the picture is captured (a test compares the pixels). Less motion on the phone: nothing moves.
- **Fixed on the way**: a story's caption disappeared from its field after drawing or moving something (it was still sent); only part of the ✕ on a text or sticker could be
  tapped; the new-room page showed a raw `{n}`; the "System" message font changed nothing; prediction answers weren't centred in their boxes.
- 11 new app tests (479 in all, analyzer clean). Not tried on a phone; French not drawn. On a 320-wide phone with text at 160% a few words are still cut or split ("Gro…" in the dock, "Langua-ge").

### 2026-12-29 — a call goes on when I leave the app (Android)
- **Cause**: Android takes the microphone away from an app that is not on screen, unless a foreground service with a notice holds it. There was none,
  so the others could stop hearing me (one-to-one and group calls).
- **`CallService.kt`** (new; type `microphone`, permission `FOREGROUND_SERVICE_MICROPHONE`): runs while I'm in a call, not while it only rings here. Notice
  with the person's or group's name, a timer and Hang up; a tap goes back to the call. The processor stays awake with the screen off.
  `CallService.show` starts it while the app is on screen (Android's rule); if Android refuses, `MainActivity.onResume` tries again.
- **TalkBie swiped away**: the Flutter engine is kept while a call is on (`MainActivity.cleanUpFlutterEngine`), and the next screen takes it over with
  its ear sensor, screen awake and small-window settings.
- **Fixed on the way** (`AppEngine.screenClosed`): an app started by a reply from a notification, then opened, closed and opened again would have
  reused an engine that was already destroyed. Never released.
- **Dart**: `OcCallScreen.notice` (sends only what changed), `CallService.away`; group calls use the same path. Hang up on the notice leaves a group call.
- **The stream closed as soon as the app left the screen**, also in a call and also on iPhone: a hang-up, a new person or a new network path was missed.
  `LiveService.hold` keeps it open until the call ends. Off screen it tells the server that no chat is open, so notifications still come.
- **Not read while I'm away**: a message that comes in the open chat while I'm in another app is read when I'm back (`LiveService.onScreen`).
- **Tests**: `test/services/call_away_test.dart` (9). The Kotlin was compiled on its own (no Gradle build). **Not tried on a real phone.**
- **Limits**: the camera stops in the background, except in the small video window. Some phone makers close background apps whatever the app does.
- **Google Play**: the foreground service declaration must name microphone. The ringing package already brings microphone, camera and phone call into the
  app's manifest, and screen sharing brings media projection, so these are to be declared too.

### 2026-12-29 — a second device
- **What** (owner's request; replaces "one device per account"): TalkBie on the main phone and up to two more phones or tablets. Sign in there, choose
  "Keep both", compare the code on both, approve on the main phone. The chats come over, and both send and receive from then on.
- **Same on both**: messages, encrypted groups and stories, what I read, marked as unread, cleared, deleted for me, saved, hidden people. Not shared: drafts and
  the settings of each phone. Calls ring on both; answering on one stops the other.
- **How**: API §8.11 "Linked devices", ENCRYPTION §9c. Each device has its own keys; a new one counts only with the main phone's signature.
- **Old app versions of other people** seal for the main phone only; the other device asks it for a copy, so it opens when both are online.
- **Found by the new tests, fixed**: the code to compare could not be made at all (work sent to another isolate held the whole service);
  after signing out and in again a device never asked for missing messages; "I don't have it" was lost when it came while the app was closed; a device
  signed out while waiting opened the chat list for a moment; after a renewed sign-in an open stream kept the old session, so signing that device
  out didn't close it and the main phone missed `deviceLink` / `authCode` (`moveSid` in `hub.ts`).
- **Checked**: 66 server checks on the local database (temporary script, removed); 34 new app tests, 522 in all; analyzer and `tsc` clean. New
  pages drawn light, night, 320 wide with text at 160%, and French. The update of rows from before (`e2eeIndexes`) replayed in a throwaway database. **Not tried on real phones; no full build.**
- **Deploy**: the server first, then the app (the new app needs the new answers).

### 2026-12-29 — GIFs, emoji, and motion on every page
- **GIFs** (KLIPY; Tenor closed on 30 June 2026): a tab in the tray under the message box, search, sent in private chats, groups and encrypted chats. They play by
  themselves, a tap stops them; on "photos only on tap" they wait for a tap. The phone asks KLIPY itself (its rules). API §8.22. Off without `KLIPY_KEY`.
- **Emoji** (owner: "we dont have emojis"): the smile button opens all 1,849 of Unicode 14, with the recent ones, search in English and French, skin tones by holding, a
  delete key. The same tray in the story editor (it had 80). Also while changing a message. Names: Unicode CLDR (`tool/gen_emojis.py`).
- **The tray** is as high as the keyboard it replaces; while searching, the pinned message, the call bar and the match bars make room.
- **Motion** (the "no motion" rule is gone): every page on `OcPage` opens part by part; marks, buttons, poll bars, codes and group calls change softly. The lock page and
  view-once photos still cover at once. `test/widgets/motion_test.dart` fails for a new page without motion.
- **Found and fixed**: the message box could stay hidden when the tray left while searching; the tray stayed behind the keyboard; not enough room on a small phone.
- **Checked**: 28 server checks of GIFs on the local database (temporary script, removed; that a deleted GIF never reaches phones was read in the code); 557 app tests, analyzer and `tsc`; drawn light, night, and 320 wide
  with bigger text in French. **Not tried** against the real KLIPY (no key yet), on real phones, or in a full build.

### 2026-12-29 — voice messages as text, the website's bubbles, no toasts over a chat
- **Bubbles** (owner: "in website we had almost every type of bubble"): the app had only four plain shapes; the website's set had not been carried over. Now ten, one
  shared shape (`oc_bubble_style.dart`, `OcBubbleBorder` for the tails), after the website's own CSS (`git show f72e84d^:apps/web/src/site/styles/site.css`). Choices made before are kept.
- **Voice messages as text**: "Show text" under each voice message (also mine), "Hide text", copy by long press, another language. The language is asked once, then
  kept. On-device recognition only (ENCRYPTION §9e). Database version 4 (`voice_texts`). iPhone: a new permission text in Info.plist; Android: the microphone's permission.
- **Android trap**: a recogniser that ignores the file it gets opens the microphone instead (its documentation): when nothing is read from our pipe 1.5 s after the
  start, it is stopped and the message says it can't be done.
- **No toasts over a chat** (owner): copied, saved, deleted, muted… say nothing (a bookmark by the time shows saved); a problem is a line over the message box, also
  when a call, a forward or a share says it. "Signed out" still shows over the next screen.
- **Checked**: 575 app tests, analyzer, `tsc`; the Kotlin compiled and `VoiceText.swift` type-checked alone; joining the text tried with 7 cases; drawn light, night, 320 wide with
  bigger text in French. **Not tried**: real recognition on any phone, a full build.

### 2026-12-30 — wallpapers for all chats or one; motion that felt wrong
- **Wallpapers** (owner: "we cannot add a wallpaper in specific conversation or globally"): there were 6 patterns, three pages deep, for all chats only. Now a page of
  its own (Account, person, group, long press in the chat list): my photo, the team's from the back office, patterns, colours; darken a picture. For one chat or for all.
  On the phone only: a chat's own one in the database (`mark:walls`), pictures in the app's folder; unused ones are deleted, my photos also at sign-out.
- **Found**: `config.wallpapers[].dim` is in percent, the API's description said 0–1: corrected.
- **Motion** (owner: "sometimes a bit abnormal"), measured before → after: message box between keyboard and tray 100 points up and down → still; a new message moved the chat 61
  points in one frame → smooth; pages slid in almost empty and their content rose after → content there from the first frame; Chats → Calls showed the tabs between → straight there;
  a wide button lost 27 points → 8; the text-size preview didn't move while dragging → follows; calls, stories and the photo editor came up at one even speed → eased; reactions
  shook (elastic) → one small spring; a far quoted message made the chat race past → fades there; the arrow back to the newest message, the swipe to reply and who is writing ease in and out.
- On iPhones the message box also kept the home bar's room above the open tray: gone.
- **Checked**: all app tests, analyzer, `tsc`; drawn in light, and in French at night 320 wide. **Not tried**: a full build, real phones, a real wallpaper from the back office.

### 2026-12-30 (2) — the website's chat themes and fonts
- **8 chat themes**, for all chats or for one, on the wallpaper's page (now "Theme and wallpaper": Account, person, group, long press in the list, step 2 of Appearance). Values taken from the
  old website's CSS (git, before f72e84d) into `design/mobile/tokens.json`; too pale colours darkened. Names of our own instead of WhatsApp, Telegram… (store rules on trademarks).
  Kept in the look (all chats) and in the database (`mark:themes`, one chat); on this phone only.
- **New bubble shape** Lines (no bubbles, all on one side with names) and **new pattern** Drawings (the website's doodles).
- **Fonts**: 9 new ones, 13 in all, 3.4 MB of files in the app with their licence (`assets/google_fonts/OFL.txt`). Nunito and Atkinson were downloaded from Google on first use: no more.
  The fonts other than ours are drawn a little smaller and lighter than before, so that all look the same size.
- **Found and fixed**: the phone's clock and battery kept the colour of the page before (white after closing a photo; wrong in Night): every page says its own now. People's names could
  hardly be read on dark bubbles: made readable, on the app's themes too. The menu of a message used the app's colours over a themed chat.
- **Checked**: all app tests, analyzer, `tsc`; the eight themes and the pickers drawn, also in French at night 320 wide with big text. **Not tried**: a full build, real phones,
  the integration test (updated for the new order of the steps, not run).

### 2026-12-30 (later): the back office sets the Navy chat theme
- Owner: "make the back office colours control the Navy theme". The "Chat theme" page had no effect since the website's chat was removed.
- `apps/api/src/chat/theme.ts` rewritten: only what the app can use (15 colours, the pattern, the bubble shape); the website's sizes, fonts and
  switches are gone, old saved ones are ignored. Defaults = the design's Navy (a test compares them with `tokens.json`).
- `navyTheme()`: the whole palette; what can't be read (4.5 to 1) goes darker or lighter in its own colour, and the page says so at the field.
- `GET /chat-api/config` → `theme` is now that palette (`themeStyle` and `adminOrigin` removed: only the old website chat used them).
- Back office page: new preview drawn from the same palette (`chat-theme-preview.tsx`).
- App: `OcChatTheme.fromServer` / `.team`, set by `ThemeService`; a broken or old answer keeps the built-in Navy. `ConfigService.refresh()` when the
  app comes back on screen (at most every 15 minutes), so texts and wallpapers changed by the team also come without a restart.
- Navy's `--off` is `#52657E` (was `#4A6485`): same rule as the server's.
- Checked: `tests/int/chat-theme.int.spec.ts` (3,000 random sets of colours), app tests, and the real page on a temporary database.

### 2026-12-30 (evening): translated messages (J9)
- Hold a message → Translate. The translation takes the place of the text, with a line saying who did it and "Show original"; "Other language" picks another. Copy takes
  what shows.
- **Who translates** (owner's choice): private and encrypted chats, the phone alone; open rooms, our server asks Google, so Kirundi and Kinyarwanda work there. No key, no
  answer or the month's free characters used: the phone tries.
- **On the phone**: Apple's translation (iOS 18 and later, 20 languages), ML Kit on Android (58 languages, about 30 MB each, asked first; the app grows by about 7 MB).
  Neither knows Kirundi or Kinyarwanda, Apple not Swahili either; Apple takes Kirundi for Indonesian, so `OcLocalLang` recognises the three by their words.
- **Kept** in the phone's database (version 5) and gone with the message: deleted, expired, chat cleared, signed out.
- **Found and fixed**: old link previews were never deleted on the server (the clean-up existed, nothing called it); "Clear chat" would have left translations behind;
  the language page said "Google" in open rooms even without a key.
- **Checked**: all app tests, analyzer, `tsc`, server tests on a temporary database; Swift type-checked and linked, Kotlin compiled against ML Kit; screens drawn in light, and in
  French at night 320 wide with big text. **Not tried**: the real Google (no key), a real phone, a full build.

### 2026-12-30 (night): files say how far they are, and one viewer for the chat's photos and videos
- Owner: no progress was shown, a file "just pops up as failed or success out of nowhere"; the viewer must go back smoothly to where the picture was, slide
  through all media of the conversation, and close on the one on screen.
- **Why photos failed**: in encrypted chats the whole photo travelled in the message as its preview, over the server's 96 KB, so it was refused after a full
  upload. Now a tiny preview; those already refused go through with Retry. Encrypting 4 MB also froze the screen for 2.3 s: now 0.15 s, in the background.
- Edited photos went as PNG: now JPEG, made by the phone (`Pictures.swift`, `Pictures.kt`).
- **Progress** (`TransferService`, `OcWatch`, `OcRing`): photo, video, document, voice message, view-once, story, sharing from another app; both ways; stop;
  the server's reason when refused. Uploads end only after 60 s of stillness.
- **Viewer** (`MediaViewerView`, `OcGallery`, `ConversationGallery`): replaces `PictureViewerView` and `VideoPlayerView`; also for people's and groups' photos.
- **Also found and fixed**: every tap on a photo waited 0.3 s for a double tap; a text waited behind a video being uploaded; a captioned photo was narrower than
  its bubble; the tests left about 31,000 temporary folders.
- **Checked**: all app tests, analyzer, `tsc`, API check; uploads over a real local connection; Swift type-checked, Kotlin compiled; screens drawn in light, and
  at night 320 wide with big text; memory while the viewer is open (under 300 MB, steady). **Not tried**: a real phone, a full build, playing a video.

### 2026-12-30 (late night): a video for a story is on the screen at once
- Owner: "Preparing 40%" stood on an all-black page. Now the editor opens with the video's first picture, then plays the original; stickers, text, drawing, caption
  and audience can be set while it is made smaller in the background.
- Share before it is ready: the button's ring and a line say how far it is ("Preparing 40%", then "2.1 MB of 3.4 MB"), and it goes by itself. Left after Share, the story
  still goes; left before, the work stops. Too long is said straight away, too big when it is ready; the editor closes with any sheet over it.
- The viewer of the chat's videos: the picture also stays until the video really moves (no black flash).
- `OcTexts.transferText` holds the words for a file on its way (chat and stories). The person's own video file is played, never deleted.
- **Checked**: all app tests, analyzer, screens drawn at 368 and at 320 wide with big text. **Not tried**: a real video on a phone.
- Owner: photos had round corners in the editor and the preview. Straight edges now, side to side, in the photo editor and the story editor; the story viewer no longer gets
  round corners while it is dragged down. The chat's viewer was already straight: it takes its bubble's corners only as it lands in it. Small pictures (bubbles, tiles) stay
  round. `test/helpers/straight_edges.dart` guards the four pages.
- **Found while checking**: on other people's stories, swiping down did nothing ("swipe up to answer" took the gesture), and a drag restarted the story. One gesture now: up
  answers, down follows the finger and closes; the story waits meanwhile and goes on from where it was; with the keyboard open, down only closes the keyboard.

### 2026-12-30 (night, last): the five small things that were left
- **Any emoji as a reaction**: a + after the eight, in the menu of a message and under a story. The server keeps a name for the known ones and the emoji itself for the
  others (`apps/api/src/chat/emoji.ts`), one per person as before. Under a bubble: up to 8, then "+3". **Server first, then the app**: an old server refuses the new ones.
- **Emoji on a photo**: the first tile among the stickers; moved, sized and removed like a sticker. One picker for all of it, `showEmojiSheet`.
- **GIFs in the viewer**: a tap opens it, and it is among the chat's photos and videos when sliding. The tap no longer stops it.
- **Several photos**: each says which it is, "2 of 4 · 1.2 MB of 3.4 MB".
- **A whole chat translated by itself**: a switch where the language is chosen; reached from the person's page, the group's page and the chat's menu in the list. Same
  rules as one message: private chats on the phone only, open rooms by Google. Only what comes on the screen, each message once, nothing said about one that can't be.
- **Found by looking at the screens**: with large text the words on a low photo covered the stop ring (one line now); the last reaction was cut by the + (closer together
  when that makes them fit, else they fade out at the edge).
- **Checked**: all app tests, analyzer, `tsc`, API check, the emoji test on the server; screens drawn at 402, 360, and in French at night 320 wide with big text (emoji
  show as boxes in those drawings). **Not tried**: a real phone, the real Google and KLIPY (no keys), a full build.

### 2026-12-30 (later): privacy policy, account deletion page and store texts
- **Website**: `/privacy` and `/delete-account`, English and French, written from what the code does (`apps/web/src/legal/`). Linked from the footer, from the app's Settings
  and from sign-up. The operator's name, place and email come from the back office: Site settings → **Who runs TalkBie** (empty today).
- **Stores**: texts for Google Play and the App Store (`apps/mobile/store/`), the answers to their forms in **`docs/STORE-FORMS.md`**, and Apple's privacy file in the app and
  in the Share extension (it was missing).
- **Fixed on the way**: deleting a member "with their messages" in the back office left their photos and files in the storage. They go too now.
- **Asked the owner**, both decided below: the odds in the app, and how store reviewers sign in.
- **Known, written in the policy, not changed**: a message deleted for everyone stays on the server; so does the help chat of a person who deletes their own account;
  Android's phone backup may take the encrypted database.
- **Checked**: the pages in a browser (1200, 1000 and 360 wide, day and night, with and without the operator's details); the back-office form; a member deleted with two messages
  and a photo on an empty temporary database; all app tests, analyzer, `tsc`. **Not tried**: a build in Xcode with the new files, a real phone, the store consoles.

### 2026-12-30 (later): no betting in the app
- Owner: TalkBie is for everyone, like WhatsApp; it is not the website.
- **Football was hidden, not closed**: with `OcFeatures.matches` off, a search for a team's name still found its match room (and its page with the odds); match rooms were also
  in Forward, in Share and under Unread. Now they are in no list (`OcFeatures.matchRooms`, in `ChatService.rooms`). The store texts, the policy and the welcome page no longer
  promise football either.
- **Out of the app**: the Odds tab of a match with its "18+ only" note, and "Hide odds" in Take a break.
- **Rewritten, English and French**: the help chat's hint ("Ask about the bonus, codes or deposits"), "Partner team" (now "TalkBie team"), the example name of a new group
  ("Bonus codes"), the promo code rule, the text of Take a break. The published version gets them too once the server's texts are seeded again.
- **Server**: members can no longer post the bookmakers' own promo codes in the chat (they were the one exception). The team still can post anything.
- The store texts no longer mention betting at all. The website is unchanged.
- **Guard**: `test/unit/for_everyone_test.dart` reads every text the app or the chat server uses, in both languages.
- **Not done then, done later the same day**: the store pictures. (The Terms and agreements: rewritten, see below.)

### 2026-12-30 (evening): the stores' reviewers can sign in
- Owner's yes. `REVIEW_EMAILS` and `REVIEW_CODE` in the server's `.env` (`src/chat/review.ts`): these addresses sign in with a code that never changes, nothing is emailed to them.
  Off when empty, too easy or badly written (the log says why, never the code). How to use it: `docs/STORE-FORMS.md` §2.
- For ordinary members only: an account with a role gets its code by email as before. Not in the back office, so that nobody there can point it at a member's address.
- Several reviewers on one address: the code never goes to the phone of the one before, good sign-ins don't count towards the hourly limit, and a two-step password left by one
  is removed at the next sign-in.
- **Checked**: `tests/int/review.int.spec.ts` (6 tests, on a database of its own) and the same through a running server with email switched off. **Not tried**: from the app on a phone.

### 2026-12-30 (evening, later): Terms and agreements of a chat app
- Owner: no football or betting in them. Now 16 points, English and French (`apps/api/src/seed/terms.ts`): who can use it (13 and over), the account, whose the content is, what is not
  allowed, reporting, what the team can do, encryption, groups, calls (no emergency calls), other services, cost, responsibility, the name, leaving, changes and law.
- **The seed**: databases that still hold an earlier set untouched (`terms-old.ts`) follow by themselves when the API starts; terms the team changed are left alone.
  `pnpm seed --force-terms` replaces them in any case and prints the ones it replaces.
- The app's Terms page has room for two-figure numbers. The guard against betting texts reads the terms too.
- **Checked**: `tests/int/terms.int.spec.ts` on a database of its own (new, old, changed, forced), the real command on another, the page drawn at 402 and at 320 wide with big text,
  all app tests. **Not checked**: by a lawyer; on the live server.

### 2026-12-30 (night): no toasts anywhere in the app
- Owner: "remove all the remaining toasts". `ToastService`, `OcToast` and the unused `SnackbarService` are gone; nothing floats over a screen any more.
- **It worked**: nothing is said (welcome, signed out, saved, joined, posted, forwarded…). Where the screen showed nothing, the button says it for a moment: "Link copied", a tick
  on Save in the photo viewer and on Send in a story, "A new code is on its way". My reaction to a story stands on a light disc; muted stories have a small crossed eye.
- **It did not work**: a line of the page (`PageNoteService`, `OcPageNotes`), in `OcPage`, home, search, stories, the photo editor, the photo viewer and calls.
  Why a call failed is said on the page behind the call, which closes; why the phone was signed out, on the start page.
- **Fixed on the way**: leaving a group that failed still went home as if it had worked; "Forgot it?" for the two-step password told its date only in a toast (now on the page);
  closing a story that no longer exists raised an error.
- **Checked**: all app tests, the analyzer, nine screens drawn (day, night, 320 wide with big text). **Not tried**: a real phone; the tests in `integration_test/` (changed, not run).

### 2026-12-30 (night, later): the stores' pictures
- Seven new pictures (start page, chats, a chat, a group with a poll, a group call, stories, chat themes) in three sets: Google Play, iPhone 6.9", iPad 13" (the app also runs on
  iPad, so Apple asks for them). Drawn from the app itself with everyday people and messages: `test/tool/render_store_test.dart`, `store/make_screenshots.py`.
- The feature graphic still said "live football scores" with a "Live scores" tag; now chats, groups, calls and stories. The old four pictures are gone.
- **Guard**: `store_texts_test.dart` checks the sizes, that they aren't see-through, and that their words have no football or betting.
- **The live server, looked at from outside**: the deploy and the terms are there. Open: "Who runs TalkBie" and `APPLE_APP_ID` (NEXT-STEPS §5 B, which was out of date and is rewritten).
- **Not tried**: `integration_test/` on a simulator (6 GB free on the disk: an Xcode build does not fit safely); the store consoles.

### 2026-12-30 (night, later): why a closed app does not ring
- Owner: "the app cannot ring in the background or when it is closed". **Cause:** a closed app is woken only by Google or Apple; the app has no
  `google-services.json` and the live server offers no phone push (`push.native: []`, so neither FCM nor APNs is set). The code was there since 15 Dec, never on.
- iPhones no longer need Firebase: `Notices.swift` asks Apple for the token (`NoticeService.appleToken`). `aps-environment` added to `Runner.entitlements` (it was missing).
- **Bug fixed (Android):** Decline while the app is closed never reached the server; the caller heard it ring for 45 s. Now the push's isolate tells it.
- A server that starts to send pushes is noticed when the configuration is read again (no new start).
- `build_play_bundle.sh` refuses to build without the Firebase file (`TALKBIE_WITHOUT_PUSH=1` to build anyway), so this can't go unnoticed again.
- Tests: `test/services/push_test.dart` (4). Swift only type-checked. **Not tried:** a real push or a real ring (needs the owner's keys and phones).

### 2026-12-30 (evening): the old name leaves the mobile app
- Owner: "replace this oddsclub everywhere you hardcoded it in the mobile app". The Dart package is now `talkbie` (every import), the chat file is
  `talkbie-chat.sqlite`, the colour theme `oddsclub` is `claret` (also in `design/mobile/tokens.json`), the test accounts are `…@talkbie.test` with the password
  `talkbie-test-1` (also `pnpm seed:test`, the API docs). Run `pnpm seed:test` once on a development database: the same accounts get the new address.
- **Phones with an older version**: the chat file is moved with its `-wal` at the first start (`ocChatFile`; if it can't be moved it is used where it is), and a picked
  theme stays picked. These are the only two places that still name it. Guard: `test/unit/old_name_test.dart`.
- **Not renamed**: the repository's folder, the `Oc…` class prefix, the server and the website (service names, Redis prefix, `theme.oddsclub.*` texts of the website).
- The owner ran FlutterFire: Android is right (`com.talkbie.app`). For iPhone it registered the screen-sharing extension (`com.talkbie.app.TalkBieScreen`), not the app;
  no effect on ringing (iPhones ask Apple), to be put right if Firebase is ever used there.

### 2026-12-31: the next page pushes this one out
- Owner: "I wanted the new page to push the current one, it looks like sliding but it fades". **Cause:** the app never set how pages change, so Android got Flutter's
  default (a quarter of the way, one page fading out, the other in); on an iPhone the page under moved a third.
- `OcPushTransitions` (`common/oc_transitions.dart`), set in `OcTheme.build` for every phone: both pages move a whole screen together. The chat list, which has its own way of coming in,
  is pushed too. The iPhone's swipe from the edge still works; right to left languages go the other way; reduce motion: at once.
- `test/widgets/page_push_test.dart` measures every frame (12 tests) and lists the 12 pages with another way of coming (calls, stories, editors, the viewer, the first pages).
- Looked at drawn frames of chats → chat and settings → theme, there and back. 687 app tests pass. Not looked at on a real phone.

### 2026-12-31 (later): calls that never rang, a false "Ringing", notifications without words or picture
- Owner: "there is no push call at all, and it shows the receiver is ringing when it's not". **Cause 1 (server, ours):** the call push had a data field `from`, a name Google
  keeps for itself: Firebase refuses such a push whole. No Android phone could ring in the background; "missed call" pushes were refused too. Now `caller` (`fcmData`), and the log says which push was refused and why.
- **Cause 2 (app):** "Ringing" was shown as soon as the server took the call. Now "Calling…" (no ringback tone) until their phone says it rings; a closed Android app says so
  from the push itself, unless notifications are off there.
- **Encrypted messages in notifications (Android):** the phone opens the message and shows its words; "New message" only when that takes too long or can't be done.
- **Pictures in notifications (Android):** the sender's photo, else initials on their colours; also on the ring. `Faces.kt`, `NoticeShowService`. The notification's colour is the app's green (it was the old claret).
- The black "No connection" bar over the chats is gone (`OcBanner` deleted). The help chat is "TalkBie team" (`chat.agentDefault`), no longer the website's `agentName` ("OddsClub team").
- **iPhone: not done.** The live server has no Apple key (`native: ["fcm"]`), so iPhones get no notification and no ring; simulators can't ring by push at all. Words and pictures there need a Notification Service Extension.
- Checked: 692 app tests, 7 new server tests, types, the changed Kotlin compiled against the real libraries. **Not tried:** a full Android build, a real push, a real phone. Needs a deploy of the API **and** a new Android build.

### 2026-12-31 (later still): the splash is the logo and the name
- Owner: "why that loading bar in the splash screen? remove it". The bar and the "Connecting…" line are gone, and `OcProgressBar` with them (nothing else used it). Test: `test/widgets/splash_test.dart`.

### 2026-12-31 (last): "Online now" comes and goes softly; the header stays
- Owner: "how it appear and disappear there are no smoothness at all, and why it scroll even the header goes". Both were so: the row was put in and taken out in one frame (the chats jumped
  about 119 points), and the header was the first line of the list, on all four tabs.
- **New shared pieces** `OcComing` / `OcSteadySliver` (`widgets/common/oc_coming.dart`): the row, each person in it, the catch-up, break and requests cards, the people in search, and
  "Online / last seen" under the name (a chat, a person's page) open and close their room softly. Who has scrolled past them sees nothing move. The green dot grows and shrinks.
- **No blinking:** someone whose connection drops stays online for 5 s (`OcLimits.onlineStays`); back within that, they never left. So "offline" shows 5 s late.
- **Header:** Chats, Updates, Groups and Calls share `_HomeTab`; logo or title, search and my picture stay, with a fine line once the list is under them. Other pages already kept theirs.
- Checked: `test/widgets/home_motion_test.dart` measures it frame by frame (largest step 14 points), drawn frames looked at. Not seen on a real phone.

### 2026-12-31 (last, part 2): All / Unread stay; profile pictures ready with the first screen
- Owner: "why this is also scroll when it mustn't", and "after splash it looks like it tries to load the profile image, it looks jumpy, when it must in the time of the splash, like WhatsApp".
- **Tabs:** All · Unread · folders are under the header, outside the list; "Online now" and the cards open below them.
- **Pictures, the cause:** `Image.network` keeps a picture in memory only, so every start downloaded every face again, and showed an empty circle meanwhile.
  Now `PictureService` keeps them on the phone (temporary folder, 60 MB at most, counted and emptied by "clear cache", erased on sign-out). A new photo has a new address, so a kept one is never old.
- **Splash:** `StartService.start` has my picture and those of the first 14 chats ready to draw before the home opens, never waiting over 1.5 s; those of 60 chats follow behind.
- The chats no longer fade in a second time while the home itself fades in.
- Tests: `test/services/picture_test.dart` (offline after a restart, first frame has the photo, slow server), `home_motion_test.dart`. Not seen on a real phone.
- Not changed: photos inside group chats, GIFs and stickers from the server are still kept in memory only.

### 2026-12-31 (last, part 3): who calls, on a sleeping Android phone
- Owner: "why there is no profile image and name of who is calling when the phone was in sleep".
- **Seen on the emulator's log of a real call:** the name arrived, the picture field was empty. The ringing plugin's page then hides the picture, and writes the name small and white over blinking
  white rings: hard to read. (Drawn on the emulator with a small test app, removed after.)
- **Our own ringing page** (`ring_page.xml`, `Rings.kt`): the name big on top, "Incoming voice call" under it, the photo or the initials on their colours in the middle. The banner of a call gets the same picture.
  The photo comes from the app's own store first (`oc-faces`), so it needs no network.
- **Server:** the call push now also has the colours (`tint`, groups too) and its words in the language of the phone that rings (it was the caller's). Without `NEXT_PUBLIC_SERVER_URL` the photo's
  address was dropped silently: now it is sent, the app completes it for a call, and the log says that the setting is missing.
- **Not known:** why the picture was empty on the live server (photo added after that call, or that setting missing there): look for `[push] NEXT_PUBLIC_SERVER_URL is not set` in its log.
- Tests: `tests/int/push-ring.int.spec.ts` (a member with a photo, a real database), `push_test.dart` (our page has every part the plugin looks for).
- Not tried: a real push on a sleeping phone; Android 13 and older (the banner is drawn another way there). An iPhone's call screen is Apple's: it shows the name, never a picture.

### 2026-12-31 (last, part 4): going through the screens
- Owner: "fix all slop, visit all screens, check their transitions, the media editor too"; text and stickers in the editor; trimming a video; "this kind of UI is slop" (the notice box).
- **Editor:** text is written on the picture and resized with a handle or two fingers, stickers too; crop, stories and photos share one editor (`oc_media_editor.dart`). **Trimming** for chats and stories
  (`OcVideoTrim`, `Videos.swift`, `Videos.kt` with `com.otaliastudios:transcoder`). A preview page before a video or document goes.
- **Faults found and fixed:** a file just sent couldn't be opened until a restart (my copy overwrote the server's: `MessageRepository.put(onlyNew:)`); the code and sign-up pages showed a wrong address (the server hides part
  of it with `****`, which the app read as bold); the Notifications page always said that they can't be turned on (now: only when the server can't reach this kind of phone, else "Allow notifications" when the phone says no);
  **a group's invite link never opened the app**, its page was there but nothing led to it (now `DeepLinkService`: App Links `/<lang>/chat/join-<token>` on both phones, and a tap on one in a chat).
- iPhone release builds had `OC_SITE_HOST = localhost`: now `avitburundi.com`.
- **"Forgot it?"** (two-step password) asks first, and says on every visit when the password goes. Signing out is always asked.
- **Notices** are plain words now (12 places), errors of fields too. Delete account: plain lines.
- **Small phones and French:** 59 pages drawn at 320, 360, 375 and 402 wide. Months in the app's language (`time.months`), "chaîne" and "discussion" everywhere in the app's French, two themes per line, short names on the group's buttons.
- Not tried: a real phone; an Android build; cutting a video on Android (compiled only); two-finger resizing outside tests; an invite link opened from another app (needs the website and a new build).
- The group's name and picture on the invite page: built in part 5.

### 2026-12-31 (last, part 5): every page says what it is about
- Owner: "you are joining what??? no more info what it does or is, and it means that there are more screens like that". The rule: a page says who or what it is about, and what its button does.
- **Invite page:** the group's picture, name, size, description, rules, and what Join does; "Open chat" when already in it; no Join without internet (try again). New API action `join-look` (looking joins nothing;
  says how many are in it, never who). On a server without it the page says that the name can't be shown.
- **The name under the title** (`OcPage.about`): Members, Invite people, Invite link, Group / Channel settings, Archive or delete, Disappearing messages, Translate into, Chat theme and wallpaper (of one chat), New poll,
  Send location, Send a contact, Data and storage of a chat, My answers. The photo editor says "To {name}".
- **Pages that explained nothing:** Security code (what to compare, or why there is none), Find channels / groups, Archived, Chat requests, Search, Update (always a button on Android), leaving a group, archiving one.
  "Join" or "Request to join" instead of "Send" under a group's questions.
- Changed words have **new keys**: the seed never overwrites a text that is in the database.
- Shared: `OcGroupHead`, `OcGroupWords`, `OcTexts.groupSize` / `groupJoin`, `ChatService.titleOf`.
- Guard: `test/widgets/page_says_what_test.dart` fails when a new page takes a chat, a group or a person and doesn't show its name. Server: `tests/int/join-look.int.spec.ts` (a real database).
- Looked at: 67 pages drawn (390 wide), again in French at 360 and with big text at 320. All app tests pass (four failed only while the computer was overloaded, and pass alone). Not seen on a real phone. The device test `integration_test/groups_test.dart` was changed, not run.
- **Order:** deploy the API before the new build, else the invite page can't show the name.
- **The website too** (owner: "yes, show the group's name and picture on the website too"): `/<lang>/chat/join-<token>` opened without the app shows the group's picture (or its initials on its colours), name, size,
  description, rules, how to join and the store badges (`apps/web/src/invite/`), in the colours of the legal pages, with nothing about betting. A dead link says so. A link sent in WhatsApp & co. now previews with the
  group's name and picture (the app's icon when it has none); before, it previewed the home page. Not indexed by search engines. Other old chat addresses still go to "Get the app".
  - `GET /site-api/room-card` also gives rules, kind, members, gradient, e2ee; the size is counted by `roomSize` (`chat/groups.ts`), shared with `join-look`. Test: `join-look.int.spec.ts`.
  - Shared: `PlainTop` (top bar of the legal pages and this one), `APP_NAME`. Fixed on the way: "Google Play" broke onto two lines in its badge on phones (home page and sign-in page too).
  - Looked at in a browser on a scratch database: English and French, day and night, 320 to 1280 wide. Not tried: a real WhatsApp preview, the live site. **Deploy the API before the website.**

### 2026-12-31 (last, part 6): icons are bare
- Owner, about the lock on a tinted circle of the Security code page: "this UI isn't in our rules and skills right?? why did you use it and check everywhere". The rule (skill `reference-grade-mobile-ui`, §0.9): **an icon has no circle,
  tile, ring or tint behind it.** Only something to press (send, record, play, back, +) or a tick has one; a group's or a person's picture is a picture.
- **App:** Security code, every empty / error page (`OcEmptyState`), every state page (`OcStatusIcon`: offline, take a break, permissions, report sent, a dead invite; its rings are gone too), Update (the badge on the logo), sharing my screen
  in a call, a call in a chat, a match event in a chat. Outline icons in the action colour.
- **Website:** the four features, the "Get the app" card, the contacts of the biography, the arrow of "all matches". **Back office:** empty tables, the figures of Members and Moderation.
- Guard: `test/widgets/bare_icons_test.dart` reads the app's code and fails on an icon in a coloured box that isn't listed as a button. The website and the back office have no such guard.
- Looked at: 67 app pages drawn, the website at 1280 and 390, three back office pages, on a scratch database. Not seen on a real phone.

### 2026-12-31 (last, part 7): a location is a map
- Owner: "why it shows coordinates not a preview like whatsapp or telegram, and how we pick the location is different".
- **In the chat:** the map around the place with a pin, its name under it (else "Location"). No coordinates. A tap opens it on a map to move around in (`PlaceViewView`), with "Open in Maps".
- **Sending:** a map under a fixed pin: where I am, any place the map is moved to, or a search. The street becomes its name, which can be changed. Works without the location permission too (move the map or search).
- **Where maps come from:** `config.maps` (`apps/api/src/chat/maps.ts`), loaded by each phone itself like the GIFs. OpenStreetMap without a setting; another service with `MAP_TILES_URL`, no new app version needed.
  OpenStreetMap may stop a busy app without notice: a service with a plan before many people use it. Search and street names: the phone's own service, no key.
- Shared: `OcMap`, `OcMapEye`, `OcMapPage` (`oc_map.dart`), no new package. A picture that can't be had after it left the screen is no error any more (`OcKeptPicture`).
- Privacy policy (en, fr), store forms, API §8.20 and encryption §9e say what the map service sees.
- Tests: `map_test.dart`, `place_contact_test.dart`, `maps.int.spec.ts`. Looked at with real map pictures: 390 and 320 wide, day and night, French with big text. `Places.kt` and `Places.swift` compile.
  Not tried: a real phone (moving with fingers, search, street names).
- **Order:** deploy the API before the new build, else there are no maps (the pin and the name show).

### 2026-12-31 (last, part 8): the background stays still for the keyboard; the styles at night
- Owner: "the background is not static: if I open the keyboard it is also pushed to the top when it mustn't", and "check our theme, some looks are not good, like glass in dark mode and others".
- **Keyboard:** the page got shorter and its background was drawn again in what was left. Now it is drawn at full height, in every style. Also fixed: the tabs and the + of home jumped up behind a dialog with a field; the
  colour of a text story and the story being answered shrank; a chat opened with the keyboard up resized its wallpaper later; the list of places found had a second background over the first.
- **Glass and Aurora at night:** no colour behind the glass, a grey slab of shadow showing through the cards, words readable through a sheet, a selected field filled with green. Now soft lights behind, light on the edges, dense
  sheets. By day the turquoise is calmer. Aurora moves at night too, and its button goes from one clean colour to the next.
- **Clay and Soft UI at night:** white glare round the cards, gone. **Bold, Flat:** calmer at night. The Comic bubble was white words on white on glass at night.
- The small previews (bubbles, font, wallpaper) show the background a chat really has.
- Tests: `theme_test.dart` (contrast in every theme and style, the background with the keyboard), `keyboard_still_test.dart` (home, stories, wallpaper; fails on a new page whose background would move).
- Looked at, drawn: 6 styles by day and night on 6 pages, glass in the other palettes, some with the keyboard up. All 782 app tests pass (2 skipped). **Not seen on a real phone**: how smooth Aurora and the blur of sheets are must be checked there.

### 2026-12-31 (last, part 9): bubbles that don't look alike
- Owner: "why bubble has almost one shape". Two causes: Rounded, Soft, Pill, Square and Leaf differed by a few pixels of corner, which can't be seen on a message of one line; and the choices were long messages shrunk to 60 %.
- **Shapes** (`oc_bubble_style.dart`): Rounded a little less round, with a clear small corner; Classic a bigger point; Curl a real hook under a round corner; Pill a capsule with room at its ends; Leaf two large round corners;
  Square no round corner at all; Card a wider stripe in the action colour. Outline, Comic and Lines as they were.
- **Soft is not offered any more** (it was Rounded again); who chose it keeps it and still sees it (`OcBubbleShape.offered`). The back office's list for the team's chat theme still has it.
- **The choices** are two short messages at the size they have in a chat, also in the strip of chat themes (`OcChatPreview(small: true)`). New texts `app.sampleHi`, `app.sampleOk` (en, fr): **deploy the API before the new build**, else their keys show.
- Tests: `bubble_style_test.dart` compares the outlines on a message of one line. Its "every shape × style" test drew before the theme had changed, so it only ever saw the one before: fixed.
- Looked at, drawn: every choice (Flat by day, Glass at night); long, short, quoted, voice, photo, failed and found messages in 7 shapes. Not seen on a real phone.

### 2026-12-31 (last, part 10): the bubbles have a tail
- Owner: "wait wait where tail???" Only Classic and Curl had one, and the app's own bubble was Rounded, without.
- **The app's own bubble is now Classic, with a tail** at the top of the first message of a run, like WhatsApp (`OcChatTheme.app`). Who never chose a shape gets it; who chose one keeps it. Rounded is a choice of its own.
- Outline (top) and Comic (bottom) have a tail too, and all tails are bigger (12 px). Pill, Card, Leaf, Square, Rounded and Lines have none.
- In Flat the other person's bubble was nearly the colour of the page's top in Silver, Ink, Dusk and most night themes (1.01 to 1.12 to 1): it has a thin edge now, around its tail too.
- The small pictures of the Theme page show the tail as well. All 783 app tests pass (2 skipped). Not seen on a real phone.
- **Navy, Sunset and Azure too** (owner: "yes, give Navy, Sunset and Azure a tail too"): Navy Classic, Sunset and Azure Curl, in `design/mobile/tokens.json` (then `gen_tokens.dart`). Every chat theme but Lines has a tail now.
  Navy's default is also in `apps/api/src/chat/theme.ts`, which the app follows: **deploy the API too**, else Navy stays without. A shape the team saved in the back office is kept (Rounded was the default, so it was never saved: it becomes Classic).
- The back office's preview of the chat theme draws the app's present shapes and tails (`chat-theme-preview.tsx`; change it together with `oc_bubble_style.dart`).

### 2026-12-31 (last, part 11): Accept on a locked phone ended the call
- Owner: "when the phone is locked or in background and accept the call it is just ending". Read in the log of the owner's phone (Galaxy S21 Ultra, Android 15, app 1.0.6): three calls, two faults.
- **Two copies of TalkBie.** `MainActivity` was `singleTop` with no task affinity, and the ringing plugin opens the app from a task of its own: Accept started a second screen with a second Flutter engine beside the one in the
  background. Both answered; the slower one was refused or found the call answered, took the ring away, and the plugin told the other copy "Ended": it hung up. Now **`singleTask`**: one copy, whatever opens it. Don't change it back.
  Side effect: with the phone's photo or file picker open over TalkBie, a tap on TalkBie's icon closes the picker.
- **One try without a network.** A phone that was asleep had no network for about 10 s; the app asked the server once and dropped the Accept in silence. Now "Connecting…" shows at once and the server is asked for up to 25 s
  (`lib/utils/patient.dart`, `ocPatient`), for groups too, and for "it rings" and Decline told while the app is closed. An offline group ring is no longer taken away.
- **Our own end of a ring is not the person's.** The plugin says Decline / Ended also when the app itself ends the ring: ignored now (`OcRing.endedByUs`). An iPhone ringing with the app in front would have declined itself.
- Tests: `push_test.dart` (the plugin's events in the order of the failed calls; `singleTask` guarded), `calls_test.dart`, `group_calls_test.dart`. On an emulator (Android 16): Accept with the app in the background gave 2 copies before,
  1 now; also 1 with the app closed, from the icon, an invite link, a share. **Not tried: a real call on a real phone with this build.** Only a new app build is needed, no API change.

### 2027-01-01: a picture for groups and channels, forms go to the wrong field, a name is enough to create
Asked by the owner. App, plus texts on the server.
- **Picture.** The server could keep one (`room-photo`) but the app had no way to set it. Now: on the create page (sent right after `room-create`; if it fails the room stays and its chat says so, no second room), in the settings (sent with
  Save, can be removed), and for admins under the picture on the group page (sent at once). `RoomService.photo`, shared block `OcPictureEdit` (Edit profile uses it too), `OcAvatar(fresh:)`.
- **Create seemed to do nothing.** The error was under a field out of sight. Every form page now has `OcPage(wrong: m.wrong)` (`ui/common/oc_wrong.dart`): after a failed try it glides to the first wrong field, shakes it and gives it the
  keyboard; also for errors the server sends, tick boxes and choices. Form pages are built whole (`cacheExtent`), so a field far up is found. A guard test fails for a form page without it.
- **Found on the way:** an error was wiped as soon as the cursor came into its field (a controller also speaks when only the selection moves). Now only typing wipes it, in all forms.
- **Ready settings** (`ocReadyRooms`): channel = everyone sees it, joins directly, reads first (as before). **Group = private: only members see it, by invitation or link, no reading before joining (it was open and public).** Like WhatsApp.
  Encryption stays off (can't be undone), "Members can message each other" stays off. All settings are folded behind one card. "New channel" has no Group / Channel choice any more. Groups that exist are not changed.
- Texts: new `rooms.ready`, `rooms.photoLater`; `rooms.err.name`, `rooms.descriptionPh`, `rooms.rules`, `rooms.rulesPh` no longer say "group". **API before the app build.**
- Tests: `test/widgets/go_to_wrong_test.dart`, `groups_test.dart`. Not tried on a real phone.

### 2027-01-01 (later): the chat menu and the folded settings open and close softly
Asked by the owner, with two pictures (the long-press menu of a chat; the Settings card of a new group).
- **Menu.** Three faults in `oc_message_menu.dart`: the chat list never said where the row is, so nothing lifted; one curve was used both ways (backwards it waits, then is gone); the blur was inside a fade, where it isn't drawn until the
  fade is over. Now the row lifts out of its place and goes back (chat list, Groups, channels, Archived: `MenuService.show(from:)`, `ocPlaceOf`), the blur grows and shrinks with it, the actions grow in and out. Same for messages.
  Tokens `OcMotion.lift / drop / ease / easeBack`. **Don't put a `BackdropFilter` in a fade, and give a closing movement its own `reverseCurve`.**
- **Parts that fold** go through `OcComing`: the settings of a new room, a question added / removed, its choices, the rows that come with Group / Channel; also the name to type in Delete group and the times of App lock, which jumped too.
  `OcComing` now opens a part taller than the screen only as far as the screen (`_Room`), else it was all there in the first moment. `ocFollowOpening`: the page goes up with what opens. Going to a wrong field waits for its part to be open.
- `rooms.ready` on the owner's phone: the live API doesn't have the new texts yet (checked: 2046 texts, not this one). **API before the app build.**
- Tests: `test/widgets/soft_open_close_test.dart` films both, both ways: no jump, a soft start, seen on its way. Not tried on a real phone.

### 2027-01-01 (later, 2): groups and channels are two things; sharing from a file manager reaches "Send to"
Asked by the owner ("group and channel are things that are different right??"; plan approved), and "we cannot share anything from file manager".
- **Two paths.** New group: who is in it (my contacts, can be skipped), then picture and name; the chosen people are invited as soon as it is made. New channel: one page (picture, name, description); it opens with its link ready to share.
  The Group / Channel switch is gone, in the app and in the back office (two buttons, two forms). Table: `CHAT-MOBILE-SCREENS.md` E3.
- **Two settings pages**, each with only what fits. Rules, join questions and blocked words are for groups; a channel that has some keeps them.
- **The kind never changes.** Removed from the app; `room-update` refuses it, and so does the collection itself (back office too). Existing ones keep everything.
- **One base** (`OcRoomForm`, `OcRoomFormPage` + parts, `OcQuestionList`); `lib/ui/views/room_form/` is gone. Who may only make channels no longer sees "New group".
- **Words.** A channel has followers, people follow it. A text that differs has a twin `<key>.channel`, English and French: `roomKey` (`packages/shared/room-key.ts`, server and website), `roomText` / `word` (app). Used on the info, people,
  invite, link, join, settings, delete, report and timer pages, the chat's gates and menus, and in the server's errors. `texts_exist_test.dart` fails when the app asks for such a text without saying which of the two it is.
  `rooms.err.name`, `rooms.descriptionPh`, `rooms.rules`, `rooms.rulesPh` say "group" again (their twins say "channel").
- **The seed never changes a text that is in the live database**, so changed wording got new keys. **API (with its seed) first, then the website, then the app build.**
- **Sharing.** Some file managers hand the file over in another form (only as the intent's address, a list, a clip): the app opened and said nothing. `Shares.kt` (`Given`) reads them all, the manifest takes any mix of files, and a share with
  nothing readable says "Couldn't read that file.". A share made during a break opens when the break ends. Zip, audio and other types are still refused (in words): the server takes PDF, Office, text and CSV.
- **Found on the way:** opening the folded settings did not pull the page up when the page was shorter than the screen (`ocFollowOpening` now follows frame by frame); people in a row that can't be tapped were greyed out (`OcPeopleStrip`).
- Tests: `new_group_test.dart`, `groups_test.dart`, `texts_exist_test.dart`, `share_test.dart`, API `room-kind.int.spec.ts`. All 818 app tests pass (2 skipped). Drawn and looked at: both paths in light and dark, and in French with big text on a
  320 px phone. Sharing tried on an emulator (Android 16). **Not tried on a real phone; `integration_test/groups_test.dart` was updated but not run.**

### 2027-01-01 (later, 3): Join on an invitation goes to the questions
- Owner, with a picture: Join on "You're invited to join …" said "Answer the required questions." and stayed there. The chat's button asked the questions only of who comes by themselves, not of who was **invited**; the server refused.
- One way to join now, `OcJoin.go` (`ui/common/oc_join.dart`), for the chat and the group page: questions first when the group has some; also when they were added after this phone last heard of the group.
- Answered from the chat, the questions page goes back to that chat (`OcOpenChat`); before, a second copy of it opened on top.
- By an invite link one still joins at once, reads, and answers before writing (the server's design, `chat/questions.ts`). App only, no API change. Tests in `groups_test.dart`. Not tried on a real phone.

### 2027-01-01 — who joined and who invited them; messages that can't be read yet
- **Stuck on "Opening this message…" (bug):** scrolling up kept the copies shown on the screen, with that line as their text, so a message whose key came later
  was opened and still showed the line until the app was restarted. `ChatService.loadOlder` now works on the messages as the server gave them (`_held`).
- **Messages from before joining an encrypted group** were sent to new members, who can never open them, and waited for good. Memberships now keep `joinedAt`, the
  group says `since`, and the app leaves those out (one opened before leaving and coming back stays). Older memberships: the day they were made.
- **A message not read yet has its own look** (`OcBubble.quiet`, `OcQuietWords`): a clock and soft slanted words, "Waiting for this message. This may take a while.";
  a lock when it can't be read on this phone. The first moment shows only the mark (`OcUnopened.opening`). It can only be deleted: no answer, copy, forward, keep, translation or reaction; not found by search; the chat list says it without a name.
- **Lines in groups:** created, joined, with the link, invited by, accepted, added, left, removed, name, picture, description, made admin. Written by `apps/api/src/chat/room-lines.ts`
  (also from the back office), who reads them in `line-rules.ts`, worded in `ChatService.sysLine`. **Where members can't see each other (the default of a group), the
  lines about people reach only its admins and the person themself.** Channels: created, name, picture, description, admin only.
- No lines for: everyone added at once by the team, rooms joined automatically by a new account, an invitation declined, a request refused, a deleted account.
- Tests: `tests/int/room-lines.int.spec.ts` (7), `test/widgets/room_lines_test.dart` (5), one in `e2ee_test.dart`. Not tried on a real phone.
- To release: the API first (new texts and the lines), then the app.

### 2027-01-02 (calls: end for all, adding people)
- **Owner:** who starts a group call must end it for everybody; someone who joined only leaves. And a one-to-one call had no way to invite somebody.
- **End for all:** `gcall-leave` by the starter closes the call in one database step (also when the server had just taken their silent phone out; not from
  an older visit). An automatic exit (no connection, alone too long) sends `stay: true`: the others go on. The red button says "End for all" for the starter.
- **Adding people** (`call-add`, `gcall-add`, `gcall-decline`; API §8.21): a one-to-one call becomes a `group-calls` record with `people` and no group. Server:
  `widen`, `ringThem`, `ringsOver` in `chat/group-calls.ts`, `callAdd` in `chat/calls.ts`; new fields `calls.adds`, `calls.moved`, `group-calls.people`,
  `group-calls.rings`. Only who was asked may see it or come in. App: "Add people" at the top right of both call pages, `CallAddView`, a dimmed tile "Calling…"
  for those who ring; `CallService.addPeople` → `GroupCallService.takeOver` moves the microphone and camera to the new call and keeps the old link until the
  new one stands. The Calls tab shows such a call while it is on (Join), and names it by its people afterwards.
- Both apps must be new enough (they say `adds` when the call starts); otherwise a line says the other person needs the latest version.
- Tests: `group-call-end.int.spec.ts` (4), `call-add.int.spec.ts` (8), `call_add_test.dart` (11). **Not tried on real phones.**

### 2027-01-02 — answers to a group's questions show as badges
- **Owner:** set a question's answer to show as a badge (everyone / admins), nothing showed. **Cause:** the server sent the badges
  (`Group.badges`), the app never drew them.
- **App:** one reader, `ChatService.badgesOf(room, uid)`, one look, `OcTag.answers` (an outline, so nobody can write themself the
  team's filled tag; the first 3, then "+2"). Shown: next to the name in the chat (first message of a run) and in the @ list, in
  the group page's members, on the person page opened from that group (all of them; not from elsewhere). `OcBubble.tags` and
  `OcListRow.tags` go under the name when there is no room. The admins' Members list now says every answer, as
  "Only admins, in the list" promises.
- **Server:** `onRoomMemberChange` also logs a member's new answers in the group's stream, so a phone that was away gets them
  from `sync` (before: only the phones connected at that moment).
- **Who has none:** who did not answer: admins (never asked; they can in "My answers"), and who was in before the question.
- **Tests:** `question_badges_test.dart` (4), `question-badges.int.spec.ts` (3). Not tried on a real phone.

### 2027-01-02 (2) — invitations come as a message, link previews show while they are looked up
- **Owner:** no notification when asked into a group, it just showed at the bottom of the list; send it in the private chat like
  WhatsApp, channels too. And no sign of a link's preview while writing; the receiver must not load it again.
- **Invitations, server:** `chat/invites.ts` (`tellInvited`, `mayInvite`), called by `room-member` and the back office. A message with an
  `invite` card in the private chat (help chat for the team), unread and with a notification; without a private chat only a
  notification. Blocked pairs can't invite each other. `Group.invitedBy`. Push kinds `invite` / `inviteChannel`.
- **Invitations, app:** `OcInviteCard`; what it offers follows the room's state (`inviteOf`); **the whole bubble can be tapped**
  (`OcBubble.onTap`, also for places and contacts). Join goes to the questions first. Invited rooms are on no list; those without a
  message wait on the Requests page (`ChatService.invites`) and on the card over the chat list. Decline on the group's page too. A
  tap on a notification drawn by the system (invitation, missed call) opens its chat on both phones.
- **Link previews:** they existed but said nothing while searching, and a link pasted and sent at once went without. Now: looked up at
  once when pasted, "Looking for a preview…" with a shimmer over the message box, and the send queue adds a late one (up to
  8 s) before the message goes, sealed with it in encrypted chats. The picture is inside the message. More address endings known.
- **Generator:** `ENUM_NAMES` in `api-docs/gen/dart.ts` keeps the name `ApiGroupKind` whatever shape uses it first.
- **Tests:** `invites.int.spec.ts` (7), `invites_test.dart` (9); whole app suite 852. Not tried on a real phone.
- **Left:** members can't send links in groups and channels (rule `mayLink`), so no preview there. A chat request still sends no notification.

### 2027-01-02 (3) — links in groups, chat requests notify, new groups are open
- **Owner's decisions:** links in groups and channels for admins only by default, changeable per group, with a check for malicious
  links; a chat request notifies (name and picture, never the note, limited, once per request) and shows a number in the app; in a new group members message and
  see each other, an announcement group can leave the writing to its admins; all of it at creation and in the settings.
- **Who writes, who sends links:** `chat-rooms.postPolicy` / `linkPolicy` (no default in the collection: it would also apply when an older room is
  read), `postsBy` / `linksBy` / `mayLink` in `chat/groups.ts`; on the wire `Group.post` / `Group.links`. `prepareSend` finds the room first, then checks the
  words. Who can't write can still go into a call that is on. Back office: three switches ("What members can do").
- **Groups from before** keep members hidden or not, as they were (people were told so when they joined); their admins can now send links.
- **Dangerous links:** `chat/link-safety.ts`: Phishing.Database (MIT, about 393,000 sites), downloaded at start and every 12 h, kept in memory as numbers; no link goes to
  anyone. Big shared hosts (docs.google.com…) are never refused as a whole: the list names some. Refused in `checkText` (everyone, the team too), and
  `link-preview` answers `unsafe` (also when a short address leads there). `LINK_SAFETY=off` turns it off. URLhaus needs an account: not used.
- **Links that aren't what they look like:** the app asks before opening one with a hidden site (`x@y`), letters of another alphabet, a number for a site, or a program
  (`OcLinks.odd`), and shows where it really goes. On the phone only, so in encrypted chats too.
- **Chat requests:** `chat/request-notice.ts`. Android draws them (and invitations from strangers) with the person's picture (`notes` at `push-subscribe`); a tap opens Requests, and
  opening Requests takes the notification away. `OcDock`: a number on Chats (`ChatService.waiting`: chats with something new, requests, invitations; not muted
  ones nor channels), smaller than before so that it doesn't hide the icon.
- **Limits:** encrypted chats: only the first link, when its preview is asked; in an encrypted group the server can't refuse a member's link (the app does). iPhone
  notifications can't show the picture yet.
- **Tests:** `open-groups.int.spec.ts` (7), `open_groups_test.dart` (10), and the real list tried once (17 s, server held up 0.16 s at most). Not tried on a real phone.
- **To release:** the API first, then the app.

### 2027-01-02 (4) — a thin border of the bubble around maps, photos, videos and GIFs
- **Seen while showing the owner the location bubble:** the map went up to the edge, so the tail of my own messages looked cut off. Photos, videos and GIFs had the same.
- **One place:** `OcBubbleStyle.frame` (4 points) and `OcBubbleStyle.picture()` (its corners follow the bubble's, in every shape); `OcBubble.wide` now means "a picture or a map, in
  its border, as wide as the bubble". The viewer grows out of the same corners. `OcPlaceCard`: the map fills a bubble made wider by a long name; its name is in line with other words.
- **Tests:** `time_on_picture_test.dart` measures the border in all 11 shapes. Looked at in light, dark and every shape. Not tried on a real phone. Only the app changed.

### 2027-01-02 (5) — all media is downloaded to the phone first, as WhatsApp does it; less space beside the sender's picture
- **Owner:** "you just load from url … that is why I didn't see the button to download", "not image only, all media", and "more space between sender and the bubble".
- **Cause:** in chats without end-to-end encryption photos, GIFs and stickers were shown straight from their web address, voice messages were fetched at each play into the temporary folder,
  and videos and documents only when opened, with nothing saying they weren't here.
- **One service:** `MessageFilesService` (see CHAT-MOBILE-API.md, "Downloading"). Three at a time, the last one asked first; a tap goes before them; stopped ones wait for a tap; failed ones are tried
  again when the network is back. Mine are kept as sent. View-once photos are never kept. `OcRoomMedia` (chat, person's page, viewer), saved messages, forwarding and voice-to-text all use it. Stories: `StoryService.bring`.
- **Settings:** Data and storage has Photos, Videos and Documents. A choice made before for photos stays. Videos and documents now come by themselves on Wi-Fi.
- **Space:** the files of these chats are now counted by kind and can be freed (they come back on a tap only). They moved from the temporary folder to `message-files`; what was there is taken along.
- **The gap:** `OcBubbleStyle.besideFace`: 20 → 12 points with a tail, 8 → 6 without.
- **Tests:** `message_files_test.dart` (each kind, queue, stop, failure, freeing, mine, view once, stories, the buttons in the chat, the gap in every shape); `file_signin_test.dart` fails if chat media is
  loaded from the web again. Looked at in light, dark and three other shapes. Not tried on a real phone. Only the app changed; no new texts.

### 2027-01-02 (6) — the files of chats stay out of the phone's own backup
- **Asked:** downloaded files must not take the member's space at Google or iCloud. Before: nothing was left out, on either platform; iPhone's `e2ee-media` had no mark.
- **Left out now:** `message-files` and `e2ee-media`, nothing else. Android: `backup_rules.xml` (up to 11) and `data_extraction_rules.xml` (since 12, also phone to phone), named in the
  manifest. iPhone: `NoBackup.swift` marks the folder. One place in Dart, `OcNoBackup.keepOut`, used by `ExpiryService.openDir` and `E2eeService.mediaDir`; the
  mark goes when a folder is deleted (signing out), so it is put again each time. No new package. The app's own backup (`BackupService`) doesn't use these folders and didn't change.
- **Checked:** Android 16 emulator, backup → uninstall → install → restore, in both ways: the database and preferences come back, the two folders don't. iPhone simulator: both folders carry the
  mark, the database doesn't. All app tests pass (897, 2 skipped); `no_backup_test.dart` (5) fails if a folder is missing from a rule. Android debug and profile builds and the iOS simulator
  build compile. Not done: Android release build (it needs the upload key), iPhone device build, real phones, a real Google or iCloud backup.
- **Found, not changed (NEXT-STEPS §6):** the real app stays on its first page on Android after a restore; saved messages are in the backup in plain text; iPhone keys can move to another
  iPhone. The first one can now happen more often: Google refuses a backup over 25 MB, and without the files it fits.

### 2027-01-02 (7) — after a restore the app opens on Welcome, not stuck on its first page
- **Owner:** fix it: secrets and the chat database out of Android's backup, unreadable secrets = signed out, but never for something that passes, and never a good database lost for it.
- **Out of the backup (Android, both rule files):** the database with its parts, the two files of secure storage, and the phone's address for notifications.
- **`OcSecrets.read`**, now the only way secrets are read: none / lost for ever (deleted, tried once) / `OcSecretsBusy` (3 tries, nothing touched). Also for an iPhone that says "none" while locked.
- **Start:** whatever goes wrong shows A2 with Try again, and it starts again when the app is opened again. The app lock's setting is read again too, so the app never opens unlocked for it.
- **Database:** `ocReadyFile` deletes the file only when its content can't be read with the key (before: after any error, also a full disk or a file in use). `OcLateDatabase` tries again
  after a failed opening (drift's own keeps the failure until the app is closed). Chats come back from the server after signing in, as before; private ones from the app's own backup.
- **Checked:** `restored_phone_test.dart` (11) and all app tests (908, 2 skipped). The real app on an Android 16 emulator: a backup made now brings back neither database nor secrets; the files of an
  old backup put in → forgotten, a new database, Welcome. Android debug and iOS simulator builds compile. Not tried: real phones, a real Google backup, a locked iPhone, signing in after a restore.
- **While testing:** the owner's S21 Ultra was plugged in and the script tried to install the test app on it; the phone refused (another signature), nothing changed there. Scripts name their device since.

### 2027-01-02 (8) — saved messages are in the encrypted database
- **Owner:** go ahead. Before: in the preferences, in plain text, those of encrypted chats too, so also in Google's and Apple's backup of the phone.
- **Now:** table `saved_messages` (database version 6), `SavedRepository`, `SavedService`; screens still go through `ChatService`. The old list moves over at the first start with a signed-in account; the
  plain copy is deleted only once the database has it. A list an old phone backup brings back is added the same way.
- **Each belongs to an account:** they stay when signing out, as the app says ("Saved messages stay on this phone"), but another account on the same phone no longer sees them. Deleting the account deletes them.
- **Never lost for a slow start:** the app's own backup, clearing a chat and freeing space wait until they are read; if they can't be, no backup is made that says there are none.
- **Checked:** `saved_messages_test.dart` (8), all app tests (916, 2 skipped; `message_files_test` "mine are kept" failed once under load, then passed 16 times and in a full run of its group: it waits 1 s for the
  disk). Android 16 emulator with the real encrypted database: moved, there after a restart, the words in no file. Android debug and iOS simulator builds compile. Not tried on real phones.
- A backup Google or Apple already holds keeps the old plain copy until the phone makes its next one.

### 2027-01-02 (9) — check before the release
- All work after `91a6475` together: app only (and docs). Analyzer clean, 916 app tests pass (2 skipped), API and website type-checks pass. `message_files_test` waits longer for a busy disk.
- **Live API:** has the newest code, but its database got no new text since 2026-12-30 13:15 UTC: 222 texts are absent, so French shows English. The automatic seed works here (scratch database: 224 added;
  an older production build also seeds at start), so the cause is on the server (`OC_AUTO_SEED`, Redis or an error in its log). To load them: `pnpm seed` in `/srv/oddsclub/current/apps/api`.
- About 26 English and 66 French live texts keep an older wording (some about football): the seed never overwrites; only `--force-strings` does, and it also replaces texts edited in the back office.
