# TalkBie mobile app — design guide (Flutter)

**Read this before building or changing any screen of the mobile app.** It explains where the approved mobile design
is, how its files work, the design system (themes, styles, type, motion), every screen, and which screens the server
already supports. Written so an agent with no earlier context can continue.

Related: `docs/CHAT-MOBILE-API.md` (every API call, event, rule), `docs/CHAT-MOBILE-SCREENS.md` (the first screen
list, 55 screens, written before this design), `https://api.<domain>/docs` (Swagger, try the API).

---

## 0. Decisions already made (do not reopen)

| Topic | Decision | Date |
|---|---|---|
| Framework | **Flutter** (iOS + Android from one code base). **Not Expo / React Native.** | 2026-12-13 (owner) |
| Design to build | The claude.ai design artifact **"TalkBie Chat mobile screens"** (slug `05407b30-7718-4014-b747-8f9269888263`, https://claude.ai/artifact/1ecdutKjjsszq25qcRPeFt), version `1797101198-69c7`, downloaded whole into `design/mobile/screens/` | 2026-12-13 |
| Version | **V2** (token-based, themable). V1 is the older claret-only draft, kept for reference | — |
| Themes | The owner wants **all the themes** of the design: the 8 colour themes (each with light and night) **and** the 6 surface styles | 2026-12-13 (owner) |
| Backend | One API for website, back office and app: `apps/api` (see `docs/ARCHITECTURE.md` §1). The app calls `https://api.<domain>` directly with `Authorization: JWT <token>` | 2026-12-12 |
| Phone notifications | Server sends through **FCM** (Android) and **APNs** (iOS) directly (`apps/api/src/chat/push-native.ts`). In Flutter use `firebase_messaging` (FCM; on iOS either FCM or the raw APNs token with `kind: 'apns'`). The Expo path in the server exists but is not used | 2026-12-13 |
| Architecture | **Foundations first** (owner, 2026-12-13: "use that skill"): the skill `foundations-first-architecture` (copy at `~/.claude/skills/synced/…/foundations-first-architecture/SKILL.md`). The shared layer (tokens, theme, surfaces, core widgets, helpers, services, models, constants, API client) is built **before any screen**; features only import it; nothing is built twice. Section 7 is the plan | 2026-12-13 (owner) |
| App framework | **Stacked** (MVVM for Flutter: packages `stacked`, `stacked_services`, `stacked_generator` + `build_runner`, and the `stacked` CLI). Every screen is a View + ViewModel; all shared logic lives in services registered once in `lib/app/app.dart`. Section 7.2 gives the layout | 2026-12-13 (owner) |
| How to start the Flutter project | **Waiting for the owner's instructions** (they said they will say how to start). Section 10 only lists proposals | — |

The design itself was not changed. The only edits to the downloaded files: they were grouped into folders (one per
canvas page) and their links (`theme.css`, links to a screen in another folder) were rewritten to relative paths so
they still work. Checksums of the untouched originals were verified against the artifact on download (427/427).

---

## 1. Where everything is

```
design/mobile/
  README.md               → points here
  tokens.json             all colours of every theme + style list + fonts + motion (machine-readable, use it to generate Dart)
  styles.css              the CSS that turns Flat into Glass / Clay / Soft / Bold / Aurora (reference for Flutter decorations)
  SCREENS-INDEX.md        every screen: code, name, file, V1 twin, size, which screens it opens   (generated)
  NAVIGATION.md           every link between screens, and which screens nothing links to            (generated)
  SCREEN-TEXT.md          all visible words of every V2 screen (copy, labels, errors, sample data)  (generated)
  generate-index.py       regenerates the three generated files: python3 design/mobile/generate-index.py (run in design/mobile)
  screens/
    canvas.json           the design canvas: pages, board positions, sizes, titles (codes), section notes
    theme.css             the canvas default colours (TalkBie light / night) used when a file opens on its own
    1-v1-original/        182  V1 · Original           old draft, claret hard-coded
    2-v2-flat/             21  V2 · Flat               20 big boards (one per group) × 5 board palettes + V2-Colours
    3-glass/                8  Glass                   7 boards × 5 board palettes + Glass-Colours
    4-clay/                 8  Clay                    same in Clay
    5-soft/                 8  Soft UI                 same in Soft UI
    6-bold/                 8  Bold                    same in Bold
    7-aurora/               8  Aurora                  same in Aurora
    8-v2-single-screens/  182  V2 single screens       ★ THE SOURCE: one screen per file, A1 … N2
```

The folders are the **pages of the design canvas**, in the canvas order (`canvas.json` → `pages`).

**What to build from:** `8-v2-single-screens/`. Each file is one phone screen (390×844 pt, a few are taller to show a
whole scroll, two are landscape 844×390). The style folders (`2-…7-`) show how whole flows look in each style; use them
to check the style rules, not as the layout source.

---

## 2. How to look at the design

- **Best:** the artifact on claude.ai (link above): the whole canvas, every board, and a live theme / style switcher.
- **Locally:** the files are plain HTML. Serve the folder and open a file in a browser at phone size:
  ```bash
  cd design/mobile/screens && python3 -m http.server 3102 --bind 127.0.0.1
  # open http://127.0.0.1:3102/8-v2-single-screens/V2-Chat-list.dc.html  (window 390×844)
  ```
  Checked 2026-12-13: screens render correctly in the **TalkBie light** theme and their links work (tapping "Sign in"
  opens the chat list…). One console error is expected: `support.js` (the design tool's runtime) is not included; it
  only powers the in-canvas theme switcher.
- **Other theme locally:** in the browser dev tools, on the root `<div data-st=…>` change `data-st` (`flat`, `glass`,
  `clay`, `soft`, `brutal`, `aurora`) and paste a palette's `values` from `tokens.json` into its `style` as CSS
  variables (`--g:#…;--w:#…;…`).
- **Search words / copy:** `design/mobile/SCREEN-TEXT.md`.

---

## 3. Anatomy of a screen file (`*.dc.html`)

```html
<link rel="stylesheet" href="../theme.css">           canvas default colours ([data-t="L"] / [data-t="D"])
<x-dc>
  <helmet>  Google Fonts (Sofia Sans + Sofia Sans Extra Condensed) + <style> with the style rules (= styles.css) </helmet>
  <div data-st="flat" data-m="L" data-t="L" style="{{ vars }};position:relative;width:390px;height:844px;…">
       data-st = surface style, data-m = light/dark mode, data-t = canvas theme; {{ vars }} = chosen palette's tokens
     … the screen: absolutely plain HTML with inline styles that only use the tokens var(--a), var(--c) …
     <a href="V2-Sign-in.dc.html"> = navigation (where a tap goes)
  </div>
</x-dc>
<script type="text/x-dc" data-dc-script>
  class Component extends DCLogic { … renderVals() {
     const V  = { palette id: "--g:#…;--w:#…;…" }     ← all colour themes (13 entries)
     const DK = { light id: its night id }              ← light → dark pairs
     const TN = { id: [name, subtitle] }                ← the 8 themes shown in the picker
     const SN = [[id, name, subtitle], …]               ← the 6 styles
  } }
</script>
```

Reading rules:
- **All colours are tokens.** A hard-coded hex in a V2 screen is either content (a team crest, a photo placeholder, a
  story gradient) or a fixed status colour. Never copy hex values from a V2 screen into the app as theme colours: use
  the token.
- Sizes are in CSS px = Flutter logical pixels (design width 390).
- `<a href>` gives the navigation (collected in `NAVIGATION.md`). Buttons without a link are actions or states shown in
  another file (variants end in a letter: `A4e` = A4 with errors).
- Text in the screens is the **real copy** to use (English); people, teams, scores and times are **sample data**.

---

## 4. Design system

### 4.1 Colour tokens (17) — every theme defines all of them

| Token | Role | Flutter name (proposal) |
|---|---|---|
| `--g` | ground: page background | `ground` |
| `--w` | wash: tint at the top of screens (gradient from `--w` to `--g` over the first ~260 px), hero areas | `wash` |
| `--c` | card / surface (sheets, rows, inputs) | `card` |
| `--c2` | soft surface (chips, search field, secondary fills) | `cardSoft` |
| `--i` | ink: main text and icons | `ink` |
| `--i2` | ink soft: secondary text, meta | `inkSoft` |
| `--a` | action / accent: the one filled button, links, active tab, unread badge | `action` |
| `--oa` | text / icon on `--a` | `onAction` |
| `--ln` | hairline borders and dividers | `line` |
| `--off` | disabled, switch track off | `off` |
| `--bad` | danger / errors | `bad` |
| `--ok` | success / online dot | `ok` |
| `--mb` | my bubble background (**can be a gradient**, e.g. Dusk) | `myBubble` (use a `Gradient`/`Decoration`, not a Color) |
| `--mt` | my bubble text | `myBubbleText` |
| `--mm` | my bubble meta (time, ticks) | `myBubbleMeta` |
| `--tb` | their bubble background | `theirBubble` |
| `--dk` | dock / floating bar (bottom tabs, overlays), translucent | `dock` |

### 4.2 The 8 app themes (picker on screen F5 "Appearance, theme")

Exact values: `design/mobile/tokens.json` → `palettes`. Each light theme has a night twin (`dark_variant`).

| Theme (id) | Subtitle | Action `--a` light / night | Night id |
|---|---|---|---|
| TalkBie (`oddsclub`) — **default** | Claret and sky, our own look | `#7B1238` / `#A9DDF7` | `night` |
| TalkBie night (`night`) | Claret after dark | — | `night` |
| Meadow (`meadow`) | Green on sand | `#1F7A3D` / `#4CC79A` | `meadownight` |
| Meadow night (`meadownight`) | Meadow after dark | — | `meadownight` |
| Cloud (`cloud`) | Blue sky, soft edges | `#1D6FA8` / `#7CC8F2` | `cloudnight` |
| Silver (`silver`) | Grey and bright blue | `#0A6CE0` / `#5AA2FF` | `silvernight` |
| Dusk (`dusk`) | Violet fading to pink (gradient bubble) | `#7A3FE4` / `#B58CFF` | `dusknight` |
| Ink (`ink`) | Plain blue on white | `#2A50C8` / `#8FA8FF` | `inknight` |

`picker_order` in `tokens.json` = the order of the swatches. `cloudnight`, `silvernight`, `dusknight`, `inknight`
exist only as night twins (not separate swatches). A "follow the phone" light/dark option should switch to the twin.

**Board palettes** (`tokens.json` → `board_palettes`): Tropical jewel (#374), Deep ocean (#87367), Vintage harbour
(#87394), Warm earth (#87405), Sunset (#87409). The style boards (folders 2–7) are drawn in these 5, one row each,
light only — candidates for comparison. They are **not** in the app's picker. Adding them is the owner's call.

**Navy follows the back office** (owner, 30 Dec 2026): the "Chat theme" page sets the Navy chat theme. The server sends the
whole palette as `theme` of `GET /chat-api/config`; `ThemeService` puts it in `OcChatTheme.team`. `tokens.json` holds the
default, used when the server's can't be read. The app's own three themes don't follow it.

**Chat themes** (`tokens.json` → `chat_themes`, generated into `oc_chat_themes.g.dart`): the same 17 colours for one chat, plus `--tk` (read ticks) and `--wp` (paper under the
drawings), a bubble shape and a wallpaper. `OcChatSkin(look:)` puts a chat in its look; inside it `context.oc` is the chat's. A name in its owner's colour goes through `ocLegible`.

### 4.3 The 6 surface styles (picker on F5, `data-st`)

The same screen, the same tokens; the style only changes how surfaces are drawn. Rules: `design/mobile/styles.css`.
They target elements by their background token (cards `--c`, their bubble `--tb`, dock `--dk`, action `--a`, my bubble
`--mb`) and the screen root in light mode (`[data-m=L]`).

| Style (`id`) | Name | Look | Flutter approach |
|---|---|---|---|
| `flat` | Flat — **default** | Clean, quiet surfaces. No extra rules | plain `Container`/`DecoratedBox` |
| `glass` | Glass | Frosted layers over colour: light-mode background gets 3 soft radial colour blobs from `--a`; cards 52 % opaque + blur 22 + saturate 1.8 + inner highlight; their bubble / dock blurred | `BackdropFilter(ImageFilter.blur(22,22))` + semi-transparent card; blobs as `RadialGradient`s behind |
| `clay` | Clay | Soft, puffy, touchable: background gradient `--w`→`--g`; cards and dock with a drop shadow plus inner light/dark shadows; action buttons glossy | outer `BoxShadow` + inner shadow (e.g. a custom painter or `flutter_inset_shadow`-style decoration) |
| `soft` | Soft UI | Shapes pressed from the surface (neumorphism): cards same colour as background, raised with a light and a dark shadow | two `BoxShadow`s (light top-left, dark bottom-right) on `ground`-coloured shapes |
| `brutal` | **Bold** (display name) | Hard edges, solid offset shadows, thick ink borders | `Border.all(width ~2, ink)` + `BoxShadow(offset: (4,4), blurRadius: 0)` |
| `aurora` | Aurora | Moving colour behind glass: Glass + background blobs animated (14 s, alternate) + action buttons as a gradient | Glass + an `AnimationController` moving the gradient; respect reduce-motion |

**How much each style shows.** The Flat boards (`2-v2-flat`) cover the full app: 20 boards, every group A–N, about 180
screens per palette. The other 5 styles (`3-glass` … `7-aurora`) only show a **sample of 21 screens** each, on 7 boards:
Start 3, Chats and stories 7, Matches 2, People and groups 2, Calls 3, Radio and watch 2, Me and settings 2. That is how
the design was made, not a missing download (checked on 2026-12-13: all 425 files are complete HTML, and every palette
row of every board has the same screens). For a screen a style doesn't show, use its Flat version from
`8-v2-single-screens` and apply the style rules above.

**As built, and what differs from the boards** (owner, 2026-12-31: "some looks are not good, like glass in dark mode"). All of it is in `oc_surfaces.dart`:
- Every style has a **night version** of its light and its shadow; the boards only had the daylight one. Glass and Aurora at night have three soft
  lights behind them (`ocGlassLights`: the theme's own colour and the two that follow it, `oc_hue.dart`), else there is nothing for glass to show.
- Kinds: `card` lies on the page, **`sheet` lies over other content** (sheets, dialogs, menus, plates on a wallpaper or a map) and is dense enough that
  nothing can be read through it. Only `sheet` and the dock blur: behind a card there is only the smooth background.
- A see-through surface has its shadow around it, never under it. A selected field or choice has its ring outside.
- **The background never moves for the keyboard.** `OcBackground` draws at full height when the page makes room; a page with something else behind it (a story,
  a photo) uses `resizeToAvoidBottomInset: false` and lifts only what is typed in. A small picture of a page uses `OcBackground(still: true)`.
- `theme_test.dart` measures the contrast of the words (4.45 or more) in every theme and style, day and night. Run it after any change of colour.

Build the style as **one place** that decorates the few surface kinds (screen background, card, soft card, their bubble,
my bubble, dock, action button). Screens must never branch on the style themselves.

### 4.4 Type

- Text: **Sofia Sans** 400–700 (Google Fonts; bundle the files in the app, don't download at runtime).
- Display: **Sofia Sans Extra Condensed** 700–800 for scores, match minutes, big numbers.
- Scale: **bigger and heavier than the G5 board** (owner, 2026-12-29: "like WhatsApp"). Sofia Sans draws smaller and thinner than Roboto and
  SF at the same number, so the numbers are higher: Display 36/800 · big 30/700 · title 26/700 · heading 21/700 · name (people, chats) 19.5/700 ·
  settings row 18.5/600 · **message 18.5/500** · button 18/700 · body 18/500 · preview 17/500 · meta 15.5/500 (times in **tabular figures**) ·
  tiny 14.5/500 · label 14.5/700 · badge 12/700. Nothing is thinner than 500. No screen sets its own size: use `OcType`
  (`test/unit/type_scale_test.dart` fails otherwise). The fonts are declared in `pubspec.yaml`, so each weight uses its own letters.
- F8 "Appearance, font" lets the user scale the chat text: apply as a factor on message text, respect the OS text size.

### 4.5 Shapes, sizes, layout

- Tap targets **44** pt minimum (most used height). Primary button 54 high, radius 27 (pill). Inputs: radius 18,
  label 13/600 `--i2` above value 17.
- Common radii: 12, 13, 16, 20, 24 (cards), full pills for chips/buttons, circles for avatars.
- Side padding 20. Top bar starts at 48 (status bar). Screen background: `--w` → `--g` gradient over 260 px.
- **One filled action per screen**, everything else quiet (text links in `--a`, soft chips in `--c2`).
- Story rings: the ring turns slowly while a story is unseen, becomes a hairline once seen.

### 4.6 Motion (board N1, `tokens.json` → `motion`)

> **New work has motion wherever it is needed** (owner, 2026-12-29; replaces the "no motion" rule of 2026-12-26). The **photo editor** moves like WhatsApp's, with its
> crop page and the story editor. All of that is in `widgets/common/oc_edit_motion.dart`.

One curve everywhere: `cubic-bezier(.2,.8,.2,1)` (Flutter: `Cubic(0.2, 0.8, 0.2, 1)`). Springs only on what you touch;
loops only for what is live. **Reduce motion turns everything off** (`MediaQuery.disableAnimations`).

| Motion | Spec |
|---|---|
| The next page, and back | 400 ms / 340 ms: it **pushes this one out**. Both move a whole screen, edge to edge, no fade, on both phones (`OcPushTransitions`, in the theme) |
| Press (every button and row) | 180 ms, scale .93, at most 8 points |
| Arrive (sections of a screen that doesn't slide in) | 600 ms, rise 14 px, sections 70 ms apart |
| Send (new bubble) | 500 ms, spring on the sender |
| Story timer | 5 s linear per card, pauses on hold |
| Next person (stories) | 550 ms cube turn |
| Score / poll sticker | 700 ms, lands at −3° |
| Reaction burst (fire to a room) | 1600 ms, drift ±50 px |
| Sheet (menus, pickers from below) | 450 ms, slide from 100 % |
| Photo or video to full screen, and back | 340 ms out of its bubble, 300 ms into the bubble of the one on screen |
| Coming and going by itself ("Online now", one person of it, a card over the chats, "Online" under a name) | its room opens in 380 ms, closes in 300 ms, while it fades; what is after it glides |
| Ring of a file on its way | glides 300 ms between two amounts; amount not known: once round in 1100 ms |

**What makes motion feel wrong** (owner, 2026-12-30; `test/widgets/motion_feel_test.dart` measures it frame by frame):

- **One movement at a time.** A page or sheet that slides in has its content on it, still (`context.pageComingIn`). Pieces arrive one after another only on a page
  that doesn't slide (welcome: `OcArrive.onFade`); what loads later still arrives.
- **Nothing jumps.** The message box stands still between the keyboard and the tray (`OcTrayHost`); the chat moves up for a new message (`OcPop`), and for who is writing.
- **The header of a tab stays** while its list moves under it, and All · Unread with it, with a fine line once something is under it (`_HomeTab`, owner 2026-12-31). Someone whose phone
  loses its connection stays "online" for 5 s (`OcLimits.onlineStays`), so nobody blinks. `test/widgets/home_motion_test.dart` measures all this.
- **Pictures of people are there with the first screen.** They are kept on the phone (`PictureService`, `OcKeptPicture`, used by `OcAvatar`); the splash waits for those of the
  first 14 chats, 1.5 s at most. One still on its way shows the initials, which turn softly into it; never an empty circle. No `Image.network` for a face.
- **Nothing races past.** A tab, a quoted message or the newest message far away: straight there.
- **No shaking or mechanical curves:** no `Curves.elastic…`/`bounce…`; pages from below use `ocSlideUp`, the first pages `ocFade` (`common/oc_transitions.dart`).
- A pressed thing gets at most 8 points smaller (`OcMotion.pressMost`), however wide. The look of the chats (sliders) changes at once; colours of a theme blend.

Shared pieces, so no screen builds its own (`widgets/common/`):

| Piece | Use |
|---|---|
| `OcPage` → `OcSections` | the parts of a page arrive one after another; a part that comes later moves in, the rest stays still. Every page on `OcPage` has it |
| `OcArrive`, `OcPop`, `OcSwap`, `OcPlop` | one thing arriving; a new message; a bar coming and going; something landing |
| `OcComing`, `OcSteadySliver` | something in a list that comes and goes by itself; in the second, nothing moves for who has scrolled past it. Never `if (…)` in the list for such a thing |
| `OcChange`, `OcMark` | one word, number or icon turning into another; a ring turning into its tick |
| `OcPulse` | rings, only while something is really going on |
| `OcRing`, `OcMovingMark`, `OcMovingText` | a file going or coming: how far, stop, try again. No spinner on a file |
| `OcMediaSpot` + `MediaViewerView` | a picture that opens full screen and flies back to its place |
| `OcQuickTap` | a tap inside something with a double tap answers at once |

`test/widgets/motion_test.dart` fails when a new page has no motion. The lock page and the view-once photo **cover at once**; only leaving them is soft.

**The tray under the message box** (smile button): Emoji · GIF · Recent · Match day · Mine, as high as the keyboard it replaces. `EmojiTray` (every emoji, recent ones,
search in English and French, skin tones by holding) is also the story editor's. Its list is `assets/emojis.json`, made by `tool/gen_emojis.py`; what the phone can't
draw is left out. While searching, the bars over the chat make room.

**The editor, trimming and other movements** (2026-12-31): page moves use `OcMotion.pageCurve`, fades `Curves.easeInOut`. The group call slides up like a call, a view-once photo fades in; every
`CustomRoute` has its own movement (`page_push_test.dart`). A video is trimmed on its strip of pictures, with two handles (`OcVideoTrim`), before it goes to a chat or a story.

**Words to know, and problems: plain words** (owner, 2026-12-31: "this kind of UI is slop, imitate Telegram or WhatsApp"). Small grey words under the thing they are about, red for a problem
(`OcNotice`, `OcNoteLine`, the error of a field). Never a box with a coloured edge and an icon. In a chat: the small centred bubble (`OcSystemNote`). `test/unit/plain_notes_test.dart` guards it.

**Small phones:** `test/widgets/small_phone_test.dart` draws 59 pages at 320 × 568 with the real fonts; nothing may overflow. A button's words shrink, they are never cut. What a setting is now goes in
`OcListRow.value`: at the end of the line, under the name when there is no room.

### 4.7 Gestures and haptics (board N2)

| Gesture | Result | Haptic |
|---|---|---|
| Swipe a message right | reply to it | light, when it passes the line |
| Hold a message | reactions + menu (C2) | medium |
| Tap story sides / hold | back / forward / pause | — |
| Swipe a story down / up | close back into its ring / reply box with quick reactions | — |
| Swipe left on a chat row | pin, mute or archive; long swipe archives (B6) | — |
| Goal moment (C11g) | — | strong double tap, once per goal, only for followed teams |
| Voice note | slide to cancel, slide up to lock hands-free (C5) | — |

---

## 5. Screen catalogue (182 V2 screens)

Full table with files, sizes and links: `design/mobile/SCREENS-INDEX.md`. Codes follow `CHAT-MOBILE-SCREENS.md` where the
screen existed there; letters after the number are variants/states.

| Group | Codes | Count | Content |
|---|---|---|---|
| A Start and account | A1–A9 | 14 | splash/connecting, chat unavailable, offline, welcome, sign in (+errors), create account (+errors), forgot password, reset waiting/declined/expired, new password, house rules |
| B Chat list | B1–B6 | 14 | list (All / Matches / Live tabs, dark, guest, empty, offline cache), search (start, results, none), online strip, requests + notifications card, row actions |
| C Conversation | C1–C14 | 34 | live match room (light, before kick-off), Lounge, private, group, channel, help chat, empty, sending and media states, message menu (mine/theirs), reply bar, composer, voice recorder/uploading, photo picker, album uploading, photo editor/crop, stickers, picture viewer, forward, match header/events, goal moment, stats, line-ups, timeline, odds, join gates, waiting for answer, members-only, message info |
| D People | D1–D3 | 11 | person card in every relation (ask first, team, chatting, request sent, wants to chat, blocked, others), send request, requests received/sent, blocked people |
| E Groups and channels | E1–E9 | 10 | group info, join with rules/questions, create, settings, members and requests, invite people, invite link, join by link (+broken), archive/delete |
| F Me and settings | F1–F9 | 9 | account, edit profile, who can message me, notifications, appearance theme/bubbles/wallpaper/font, language |
| G Foundations and shared | G1–G5 | 8 | confirm dialogs (leave, delete, block), lines of the page, avatars, skeletons, empty states, foundations |
| H Team | H1–H2 | 3 | team inbox, moderation on a message, help chat seen by the team |
| I Proposed in the doc | I1–I8 | 11 | follow a match, prediction poll + my predictions, bet slip card, live score on lock screen, saved messages, folders and pinned chats, take a break (+list during break), mentions, mention picker |
| J What the doc forgot | J1–J14 | 16 | choose your teams, while you were away, spoiler shield, report (+sent), delete account, permission primer/denied, shared media, search in chat, translated messages, security, data and storage, update needed, travel through the match, share my profile |
| K Calls and screen sharing | K1–K16 | 23 | incoming call (+banner), ringing, voice/video call, options, add people, watch-along call, group grid, lobby, share screen (start, sharing, over apps, watching, landscape), picture-in-picture, weak connection, ended, no answer, calls list, calls in a chat, who can call me |
| L Radio | L1–L12 | 13 | radio home, player, match commentary, listening together, options, guide, find a station, mini player, radio in a chat, station shared, lock screen, states, replays |
| M Watch and streaming | M1–M13 | 13 | watch, live stream with chat (+landscape), options, upcoming, go-live setup, you're live, summary, unavailable, picture-in-picture, replay with big moments, cast, weak connection |
| N Motion guide | N1–N2 | 2 | motion, gestures and haptics |

Chat list (B1): header with the TalkBie mark, Search and My profile; a **stories row**; filter tabs **All · Matches ·
Live · Groups · Unread**; a live match card; the chats. Bottom dock: **Chats · Calls · Radio · Watch**.

---

## 6. Design ↔ API: what the server supports today

Legend: ✅ the API has it (see `docs/CHAT-MOBILE-API.md`) · 🟡 partly / needs a small server change · 📱 app only (no
server needed) · ❌ needs new backend work (not started).

| Screens | Status | API / notes |
|---|---|---|
| A1 splash, A2 unavailable | ✅ | `GET /chat-api/config`, stream `hello`; "chat off" from config settings |
| A2n offline, B1x offline list (no bar over it) | 📱 | local cache of the last `hello` / history |
| A3–A8 welcome, sign in, sign up, forgot, reset status, new password | ✅ | `login` / `signup` / `reset` with `x-oc-client: app` → token; `forgot`, `reset-status` |
| A9 house rules | ✅ | `rules` |
| B1 chat list, tabs, dark, guest, empty | ✅ (stories ❌) | stream `hello` (rooms, private chats, groups, unread), `match-api/list`; **stories row has no backend** |
| B2 search | 🟡 | people: `people`; groups: `groups`; message search ❌ |
| B3 online strip | ✅ | stream `peers` / `peersDelta` |
| B4, B5 requests + notifications card | ✅ | `chat-request`, `chat-respond`, `push-prefs`, `push-subscribe` |
| B6 row actions | 🟡 | mute ✅ (`mute`); **pin and archive a chat ❌** (could be app-local first) |
| C1 rooms (match, Lounge, private, group, channel, help) | ✅ | `send`, `history`, stream `msg`, `presence`, `seen`, `receipt` |
| C1s/C1m sending and media states | ✅ | optimistic `clientId`, upload endpoints |
| C2 message menu (theirs: Reply, Forward, Copy, Translate, Save, Report · mine C2m: Reply, Edit, Copy, Pin, Message info, Delete) | 🟡 | reply ✅, react ✅, forward ✅, delete ✅ (`remove`), report ✅, copy 📱, message info 🟡 (C14), **edit ❌** (no `edit` action), **pin a message ❌**, translate ✅ (J9), save ❌ (I5) |
| C3 reply bar, C4 composer, C5 voice, C6 photos, C7 editor, C8 stickers, C9 viewer | ✅ / 📱 | uploads `image` / `voice` / `sticker`; editor and crop are app-side; personal stickers `stickers` |
| C10 forward | ✅ | `forward` |
| C11, C12 match header, events, stats, line-ups, timeline, odds | ✅ | `match-api/detail` → `details` (stats, line-ups, events from API-Football); check fields per screen |
| C11g goal moment | 🟡 | needs "followed teams" (J1 ❌) and a goal event pushed live (match data is polled today) |
| C13 gates, waiting, members-only | ✅ | `perms`, `access` events, `group-join`, private chat status |
| C14 message info | 🟡 | receipts give delivered/read **positions**, not per-person times in groups |
| D1–D3 people, requests, blocked | ✅ | `profile`, `chat-request`, `chat-respond` (accept/decline/cancel/block/unblock), `pm-policy` |
| E1–E9 groups and channels | ✅ | `groups`, `group-join` (questions), `room-create`, `room-update`, `room-remove` (archive/delete), `room-members`, `room-member`, `room-info`, `room-invite`, `join-link`, `room-color` |
| F1, F2 account, edit profile | ✅ | `profile`, avatar upload |
| F3 who can message me | ✅ | `pm-policy` |
| F4 notifications | ✅ | `push-prefs`, `push-subscribe { native }` |
| F5–F8 appearance | 📱 | local; wallpapers from `config.wallpapers` |
| F9 language | ✅ | `config.languages`, header `x-oc-locale` |
| G shared, N motion/gestures | 📱 | — |
| H1, H2 team inbox, moderation | ✅ | team (staff) actions §8.9: `thread`, `mute`, `remove`, reports |
| I1 follow a match | ❌ | |
| I2 prediction poll, my predictions | ❌ | |
| I3 bet slip card | ❌ | message type + partner data |
| I4 live score on lock screen | ❌ | iOS Live Activity / Android ongoing notification + server pushes on score change |
| I5 saved messages | ❌ (or 📱) | |
| I6 folders and pinned chats | ❌ (or 📱) | |
| I7 take a break | 📱 (🟡 to sync across devices) | |
| I8 mentions, mention picker | 🟡 | picker from `room-members`; a mentions feed and mention notifications ❌ |
| J1 choose your teams | ❌ | favourite teams on the profile |
| J2 while you were away | 🟡 | unread from `hello` + `history`; a summary ❌ |
| J3 spoiler shield, J13 travel through the match | 📱 | uses match events |
| J4 report | ✅ | `report` |
| J5 delete account | ❌ | |
| J6 permission primer / denied | 📱 | |
| J7 shared media, J8 search in a chat | ❌ | need server queries (by type, by text — texts are encrypted at rest, see `docs/ENCRYPTION.md`) |
| J9 translated messages | ✅ | `TranslateService`; phone in private and encrypted chats, Google in open rooms (API §8.23). The header's "translate the whole chat" is not built |
| J10 security | ✅ | two-step password (on / change / off, stop a pending removal), this device, my other devices (approve a new one by its code, sign one out; from the main phone only) + earlier devices, blocked, delete account; "Lock the app" of the design not built (needs a fingerprint / face package) |
| J11 data and storage | 📱 | |
| J12 update needed | 🟡 | add a minimum app version to `config` |
| J14 share my profile | 🟡 | needs a public profile link / deep link |
| K1–K16 calls and screen sharing | ❌ | needs real-time media (WebRTC + TURN, an SFU for group calls, e.g. LiveKit), call signalling, VoIP push (CallKit / ConnectionService), "who can call me" setting |
| L1–L12 radio | ❌ | stations / streams source, programme guide, background audio |
| M1–M13 watch and streaming | ❌ | video streaming (rights!), go-live ingest, replays, cast |
| Stories (B1 row, story replies, Account highlights) | ❌ | new collection + upload + 24 h expiry + viewers |

The ❌ items are product features **drawn but not built anywhere** (not on the website either). Before building any of
them, confirm scope with the owner; most need new server work in `apps/api` first.

---

## 7. Architecture: foundations first

The app follows the **foundations-first** rule (section 0): first the shared layer, then the features on top of it.
A feature never makes its own button, colour, date format, API call or model. If something looks reusable (used, or
likely used, in 2 or more places), it goes into the foundation **first**, then the feature uses it.

### 7.1 Inventory: what already exists and must be reused (not redrawn, not rewritten)

| Need | Already there | How the app uses it |
|---|---|---|
| Colours, themes, night twins | `design/mobile/tokens.json` (17 tokens × 13 palettes, `dark_variant`, `picker_order`, default) | **Generate** the Dart theme file from it with a script; never type colour values by hand |
| Surface styles | `design/mobile/styles.css` (the 6 `data-st` rules) + §4.3 | one `OcSurfaces` helper that turns those rules into decorations |
| Type, motion, shapes, gestures | §4.4–4.7, `tokens.json` → `fonts`, `motion`; boards G5 Foundations, N1 Motion guide, N2 Gestures | one constants file each |
| Shared screens / widgets | group **G**: G1 confirm dialogs (leave, delete, block), G2 lines of the page (no toasts), G3 avatars, G4 skeletons, G4e empty states, G5 foundations (actions: one filled action per screen, text link, filter chips with counts; story rings) | the core widget set (7.2 step 2) |
| Copy | `design/mobile/SCREEN-TEXT.md`; the server sends texts in `GET /chat-api/config` | one translation layer; no string literals in widgets |
| Avatar gradient rules | `packages/shared/gradient.ts` (format `linear-gradient(135deg, #RRGGBB, #RRGGBB)`, random readable pair, first colour for names) | port **once** to `lib/utils/gradient.dart`, same regex and rules as the server |
| Settings, stickers, wallpapers, rules, languages, push kinds | `GET /chat-api/config` (`CHAT-MOBILE-API.md`) | one `ConfigService`, loaded at start, cached |
| Every API call | Swagger `/docs`, raw spec `GET /docs/openapi.json` (`apps/api/src/api-docs/openapi.ts`) | the app's API client is **generated from the spec** (7.3), not hand-written |
| Live events | `GET /chat-api/stream` (SSE, `CHAT-MOBILE-API.md` §7) | one `LiveService` that every feature listens to |
| Room ids / deep links | `CHAT-MOBILE-API.md` §4 | one router; the same ids as the website |

### 7.2 The foundation layer (built in this order, before the first feature screen)

The app uses **Stacked** (section 0). Layout, following what the `stacked` CLI generates (`stacked create app`,
`stacked create view <name>`, `stacked create service <name>`, `stacked create dialog|bottom_sheet|widget <name>`):

```
lib/
  main.dart               setupLocator(), setupDialogUi(), setupBottomSheetUi(), runApp
  app/
    app.dart              @StackedApp(routes: [...], dependencies: [...], dialogs: [...], bottomsheets: [...])
                          the ONE place every route, service, dialog and sheet is registered
    app.locator.dart      generated (get_it locator)      ┐
    app.router.dart       generated (routes + arguments)  │ never edit: `dart run build_runner build`
    app.dialogs.dart      generated                       │
    app.bottomsheets.dart generated                       ┘
  services/               FOUNDATION — business logic and state shared by views (registered in app.dart):
    api/                  the client generated from the OpenAPI spec (7.3) + auth interceptor + error mapping
    api_service.dart      thin wrapper over the generated client (LazySingleton)
    session_service.dart  token in secure storage, refresh, signed-in member (reactive: ListenableServiceMixin)
    config_service.dart   GET /chat-api/config, cached (InitializableSingleton: loaded before the first view)
    live_service.dart     the one SSE stream; exposes typed event streams; reconnect; closes in background
    chat_service.dart     rooms, messages, unread, presence built from config + stream (reactive)
    sync_service.dart     the sync engine: send queue (opId per message) first, then `sync` from the cursor
    db/                   the phone's database (Drift / sqlite): oc_database.dart (tables, schemaVersion,
                          migrations; .g.dart generated) and oc_repositories.dart (messages, profiles, send
                          queue, sync position); only services use them, screens read ChatService
    e2ee_service.dart     end-to-end encryption (Signal protocol): keys, sessions, sealing what the send queue sends,
                          opening what arrives (kept opened), group sender keys, encrypted attachments, security codes;
                          ChatService shows messages through it. e2ee/: the key store over the database
                          (oc_signal_store.dart) and the envelope / attachment crypto (oc_sealed.dart). The phone's
                          database itself is encrypted (SQLCipher, key in secure storage)
    device_service.dart   this phone's id (made once, secure storage), name, platform, app version (`auth-start`)
    security_service.dart a sign-in code asked elsewhere for my account (`authCode` → "It wasn't me" = auth-deny);
                          J10 state: `security` + `devices`, two-step set / off / reset-cancel (reactive);
                          signed in on another device (`signedOut`) → signed out here at once, with the reason
    deep_link_service.dart the sign-in link of the email (https://<site>/signin#…, app_links) → SessionService
    theme_service.dart    chosen theme, night, style, bubbles, wallpaper, font size; persisted (reactive)
    storage_service.dart  preferences + secure storage
    push_service.dart     FCM / APNs token → push-subscribe
    l10n_service.dart     translations (server texts + app-only strings)
    logger_service.dart
    (from stacked_services: NavigationService, DialogService, BottomSheetService, SnackbarService)
  models/                 FOUNDATION — one model per thing + mappers from the generated API types; OcError
  ui/
    common/               FOUNDATION — theme and helpers:
      theme/              oc_colors.g.dart (generated from tokens.json), oc_theme.dart, oc_surfaces.dart,
                          oc_type.dart, oc_motion.dart, oc_shapes.dart
      ui_helpers.dart     spacing, sizes
    widgets/common/       FOUNDATION — the core widgets (step 2); plain widgets, no business logic
    dialogs/              FOUNDATION — confirm dialogs G1 (leave, delete, block), shown through DialogService
    bottom_sheets/        FOUNDATION — sheets (message menu, options…), shown through BottomSheetService
    views/                FEATURES — one folder per screen: <name>_view.dart + <name>_viewmodel.dart
                          (start/, sign_in/, chat_list/, conversation/, person/, group_info/, account/, …)
  utils/                  FOUNDATION — gradient, time/score/number formatting, validators, extensions
  constants/              FOUNDATION — storage keys, limits; route names come from app.router.dart
test/
  helpers/test_helpers.dart   generated mocks of every registered service (stacked CLI)
  services/  viewmodels/      a test per service and per ViewModel
tool/gen_tokens.*             tokens.json → ui/common/theme/oc_colors.g.dart
```

**Stacked rules for this app:**
- A **View** only draws: it reads its ViewModel and the theme, and uses widgets from `ui/widgets/common/`. No API
  calls, no business logic, no `setState` for data.
- A **ViewModel** holds the screen's state and actions. Pick the base class by need: `BaseViewModel` (simple),
  `FutureViewModel` (loads once: busy / error / data drive the skeleton, error and empty states), `StreamViewModel`
  (live data from `LiveService`), `ReactiveViewModel` (follows reactive services such as `SessionService`,
  `ThemeService`, `ChatService`). Use `setBusy`, `runBusyFuture` and `setError` instead of own loading flags.
- ViewModels get services through the locator (`locator<ChatService>()`); they never call each other and never hold
  another screen's state. Shared state belongs in a service.
- Navigation, dialogs and sheets only through `NavigationService`, `DialogService` and `MenuService`, so ViewModels stay testable.
- **No toasts, nowhere** (owner's rule, 30 December 2026; before that only not over a chat). Nothing floats over a screen:
  - *it worked*: nothing is said, the screen shows it. When nothing on the screen changes (a link copied, a photo saved, a story answered, a new code sent)
    the button itself says it for a moment;
  - *it did not work*, or something has to be known: `PageNoteService.say(...)`, a line that is part of the page. `OcPage` has it (over its buttons, else under
    its header); a page with its own frame adds `OcPageNotes` and an `OcPageNoteSlot`; a chat has it over the message box. It goes by itself after 8 seconds or
    with a tap; a form keeps it until the next try. `leaving: true`: the page closes, so the one after it says it.
  - Guards: `test/widgets/no_toast_test.dart`, `test/widgets/said_by_button_test.dart`.
- Anything two ViewModels need goes into a service or `utils/` first (the foundations rule).
- Variant screens (`A4e`, `C1s`, `G4`, `G4e`) are states of one View + ViewModel, not separate routes.

| Step | What | Done when |
|---|---|---|
| 1 | **Tokens and theme**: script `tool/gen_tokens.dart` (or Python) → `oc_colors.g.dart`; `ThemeExtension<OcColors>`; light/night via `dark_variant`; `myBubble` as a decoration (gradient in Dusk); `OcStyle` enum + `OcSurfaces` (background, card, softCard, theirBubble, myBubble, dock, actionButton); fonts bundled (Sofia Sans, Sofia Sans Extra Condensed, OFL); tabular figures; motion and shape constants; reduce-motion respected | a gallery screen shows G5 Foundations correctly in **all 8 themes × light/night × 6 styles** |
| 2 | **Core widgets** (each with its loading, empty, error state where it applies): `OcButton` (filled action, quiet, text link; pill 54 high, radius 27; press scale .93 / 180 ms), `OcIconButton` (44 pt target), `OcTextField` (+ error text, password eye), `OcChip`/filter tabs with counts, `OcAvatar` (initials on gradient, sizes, online dot, story ring: turning while unseen, hairline when seen), `OcListRow` (chat row, person row, settings row with switch / chevron), `OcSwitch`, `OcSegmented`, `OcSheet` (grabber, 450 ms), `OcConfirmDialog` (G1), `OcNoteLine` (G2), `OcSkeleton` (G4), `OcEmptyState` (G4e), `OcErrorState`/offline banner (A3, B1 offline), `OcHeader` (back, title, actions), `OcDock` (Chats · Calls · Radio · Watch), `OcSearchField`, `OcBadge` (unread count), `OcLiveDot`/match score chip, message bubbles (`OcBubble`: mine/theirs, reply quote, reactions row, time + ticks) | every widget appears in the gallery in every theme and style; no widget reads a colour that isn't a token |
| 3 | **Utils and helpers**: gradient, time/score/number formatting, validators matching the server rules, string and list extensions | unit tests for each |
| 4 | **Core services** (Stacked services registered in `app.dart`): generated API client + one auth interceptor (`Authorization: JWT <token>`, `x-oc-client: app`, `locale`), `refresh` before expiry, error mapping to `OcError`; session (secure storage); config; live stream (one per app, reconnect, replace state on `hello`, close in background); storage; push; logger; router; env | sign in → config → stream works against a dev API from service tests, with no feature screen yet; `test_helpers.dart` mocks every service |
| 5 | **Shared models and errors**: one per concept, mappers from API types | no feature defines its own model |
| 6 | **Constants and configuration** | `grep` finds no route strings, storage keys or limits written inside `ui/views/` |
| 7 | **API foundation (server side, `apps/api`)**: see 7.3 | the Dart client is generated from the spec in CI |

### 7.3 API foundation (server side) — done 2026-12-13

All six pieces the skill asks for exist. Regenerate everything with `pnpm api:docs`; `pnpm api:check` (run by CI)
fails when a generated file is stale, an action is undocumented, or the spec changes in a way that would break the
app compared with `origin/main` (pass `--allow-breaking` on purpose).

| Piece | Where |
|---|---|
| 1. Typed schemas (models + every stream event, `StreamEvent` with a `type` discriminator) | `apps/api/src/api-docs/schemas.ts`, used by `openapi.ts`; output `docs/api/openapi.json` (also served at `/docs/openapi.json`) |
| 2. Errors per action (status → error keys and English text), read from the chat service code | `apps/api/src/api-docs/gen/errors.ts` → `errors.gen.ts` |
| 3. Test accounts (`pnpm seed:test`) and a fake push channel (`PUSH_TEST=on`, `/docs/test-push`); football data runs without a key (empty lists) | `apps/api/src/scripts/seed-test.ts`, `src/chat/push-native.ts`; see CHAT-MOBILE-API.md §3 |
| 4. Postman collection | `docs/api/oddsclub.postman_collection.json` (`gen/postman.ts`) |
| 5. Breaking-change check in CI | `gen/breaking.ts`, `.github/workflows/ci.yml` |
| 6. Dart client from the spec (own small generator, no Java tool: typed classes, enums with `unknown`, a sealed `ApiStreamEvent`, an `OcTransport` interface so tests swap the HTTP layer) | `gen/dart.ts` → `apps/mobile/lib/services/api/generated/` (never edit by hand) |

Open point: error answers carry the translated text only (`{ error }`), no machine code. The app shows the text as is;
if it ever must react to a specific error, add an `code` field on the server first.

### 7.4 Flutter: how to map the design (proposal, confirm with the owner)

- **Theme:** generate a Dart file from `tokens.json` (17 tokens × 13 palettes). Expose them as a
  `ThemeExtension<OcColors>`; `myBubble` must be a decoration (gradient in Dusk). Light/night via `dark_variant`.
- **Style:** an enum `OcStyle { flat, glass, clay, soft, bold, aurora }` and one `OcSurfaces` helper that returns the
  decoration for: background, card, softCard, theirBubble, myBubble, dock, actionButton (section 4.3). Screens only ask
  for "a card", never for "a glass card".
- **Saved choices:** theme, style, bubble shape, wallpaper + darkness, font size → local storage (the website keeps them
  in local storage too; no server field today).
- **Fonts:** bundle Sofia Sans and Sofia Sans Extra Condensed (OFL licence), tabular figures for times and scores.
- **Motion constants** in one file (section 4.6); every animation checks reduce motion.
- **Navigation:** follow `NAVIGATION.md`; deep links use the website's room ids (`CHAT-MOBILE-API.md` §4) so a shared
  link opens the same room.
- **Data:** one API client (base URL from build config), the SSE stream for live events, token in secure storage,
  `presence { room: null }` and stream close when the app goes to the background (`CHAT-MOBILE-API.md` §2).
- **Screens as states:** variants (`A4e`, `C1s`, `G4` skeletons, `G4e` empty) are states of one View + ViewModel, not
  separate routes.
- **Theme switching (Stacked):** `ThemeService` is reactive; the root `MaterialApp` rebuilds from it, so picking a
  theme or style on F5 changes every screen at once.

---

## 8. Suggested build order (proposal)

0. **Shared foundation** (section 7.2, steps 1–7, and the API foundation in 7.3). **Done 2026-12-13** except the
   push service (needs the Firebase / Apple settings), `OcSegmented` and `OcNoteLine` (built with their first screen). No feature screen starts before
   it is done. Output: the gallery app showing every core widget in every theme and style, and sign in → config →
   stream working from a test.
1. Start and account (A1–A9). **Done 2026-12-13** (`lib/ui/views/`: startup, chat_unavailable, welcome, sign_in,
   sign_up, forgot_password, reset_status, new_password, house_rules; flow in `StartService`). Differences from the
   design, because of the API: sign-in uses the **email** (no separate username), one name field (the server has no
   display name + username pair), no step bar (A5 → home; ticking 18+ accepts the rules), no "tries left" count
   (the server doesn't send it), reset links are approved by the team (no email link), no "Chat with help" on A7 and
   no "Tell me when it's back" on A2 yet (no API). Photo on A5 waits for the photo picker (C6). Team accounts sign in
   on the same screen (the app tries `teamLogin` when the member sign-in fails).
2. Chat list (B1–B5, without stories). **Done 2026-12-13** (`ChatService` = all chat data from the stream;
   views `chat_list`, `search`; sheet `requests`). B1 with tabs All · Matches (unread count) · Live (count) ·
   Upcoming · Groups · Unread, match cards, ~~B1g guest card~~ (removed 2026-12-14: the app has no guests), ~~B1x offline banner~~ (removed 2026-12-31, owner: no black bar; the list kept on the phone just shows),
   B3 online strip, B4 requests (Accept / Decline / Block), B6 long-press (mark read, mute, leave), B2 search (chats by
   name, people from `people`, recent searches, nothing found). Not done: **B5 notifications card** (needs the push
   service and the Firebase / Apple settings), stories in the top strip (no API: the strip shows who is online), pin /
   archive / folders in B6 (no API). Opening a conversation (C1) and a person (D1) show "comes in a next update".
3. Conversation core (C1–C10, C13) + uploads + push (F4). **Done 2026-12-13 except media input and push**:
   C1 one screen for every kind of chat (header with typing / online / last seen / members / who's here; days,
   "New messages", runs, avatars, author colours, ticks incl. sending and failed + Retry, reactions, replies, forwarded
   label, photos with blurred preview, voice waveform, locked / expired cards, goal and card rows; older messages on
   scroll; jump to latest; swipe to reply; typing presence; read / delivered receipts), C2 message menu (lift + blur,
   5 reactions, Reply · Forward · Copy · Message info · Report · Delete with confirm), C3 reply bar, C4 composer (rules
   checked on the phone first, slow-mode count-down, counter near the limit), C9 picture viewer (pinch-zoom, drag
   down), C10 forward (≤ 5 chats), C11 match header + event rows, C13 every gate (sign in, rules, muted, read-only,
   team-only lounge, channel, join / ask / requested / invited, answer questions, waiting, blocked), C14 message info.
   **Not done, need packages the owner adds**: C5 voice recording and voice playback (a recorder + an audio player),
   C6 photo picker, C7 editor, C8 stickers (an image picker), Save to phone. (C12 match stats and E2 join
   questions were done later, see step 4.)
4. Match data in rooms (C11–C12) — **C12 done 2026-12-14**: Match stats opened by tapping the match room's
   header; score, HT / ET / pens, stadium and referee; tabs only for what the match has: Statistics (bars), Line-ups
   (pitch from the formation, coach, substitutes), Timeline (newest first, half-time marker), ~~Odds before kick-off~~ (taken out 2026-12-30: the app is for everyone)
   (the outcome that came true marked); "Open the match chat" when opened from elsewhere. Not done: "Both teams to
   score" (no such data) and the live "Now" row of the design —, people (D) — **D done 2026-12-14**: D1 person card in every relation (team,
   chatting, ask first, anyone, closed, request sent, wants to chat, blocked, me, signed out, role without private
   chats), D2 send request with a note, D3 requests (Received · Sent), D3b blocked people; opened from search, the
   online strip, chat headers and avatars, the account menu —, groups (E) — **E done 2026-12-14**: E1 group info, E2 join questions (and "My answers"), E3/E4 a page for groups and one for channels
   (since 2027-01-01, on one base: `ui/common/oc_room_form.dart` + `OcRoomFormPage` and its parts), to create and to change (name, about, rules, colours, how to join, who sees it, read before joining,
   forwarding, join questions editor, blocked words), E5 members · requests (with answers) · invited, co-admin, remove,
   E6 invite people, E7 invite link (copy, new, off; needs the server's SITE_URL), E8 join by link (screen ready; opening
   links from outside the app needs deep-link setup + a package), E9 archive / delete (name typed). Not in the API, so
   not built: per-group slow mode, polls, calls, spoiler shield, link expiry, QR code and the system share sheet (packages). Room pictures: done 2027-01-01 (new room, settings, group page) —, settings (F, appearance uses the theme layer from step 0) — **F done 2026-12-14**, from the V2 designs: F1
   account (replaces the account sheet), F2 edit profile (name, colours, remove photo), F3 who can message me, F4
   notifications (lock-screen text, muted groups), F5–F8 appearance in 4 steps (day themes + style + night; 4 bubble
   shapes + text size; 6 drawn wallpapers + dim at night; 4 fonts), F9 language. V2 differs from the older spec
   (website chat themes): V2 wins. Not in the API, not built: who can call me, security, data and storage, take a
   break, story highlights, my club, the match-alert switches and quiet hours. Photo upload and photo wallpaper need
   the image picker; the on / off switch for this phone needs the push service —,
   team (H) — **H done 2026-12-14**: H1 team inbox (Waiting · All, count on the list), H2t a member's help chat
   (loaded on open, "Reply as …", last seen), H2 moderation (report counts on messages, Mute / Unmute a member, Delete
   any message; group admins: Remove from room). Not in the API (stay in the back office): tags, assignment, warnings,
   notes, timed mutes, bans.
5. App-only extras (I7, J3, J6, J11, J13) and small server additions (edit message, pin/archive, update-required, delete
   account).
   **I7 and J3 done 2026-12-14** (V2 designs). I7 Take a break, from Account: 1 hour / Tonight (until 08:00) / 24 h /
   7 / 30 days; while it lasts the live stream stays closed (nobody sees me online, messages wait on the server), the
   chat list shows the break card with "End break now", chats are "Paused" and don't open,  it ends by
   itself (also after a restart) and on sign-out. J3 Spoiler shield, per room (lounge, matches, groups; kept on the
   phone): goal / card rows and others' messages with a score ("2-1", "3:0", not "20:30") or a goal word
   (`app.spoilerWords`) become "Tap to see score", the match header hides the score, the list preview says it is hidden.
   Not built: "Still tell me final scores" (push), bet slips (none in the app), J13 (no design). **Waiting for packages
   the owner adds**: J6 permission primer / denied (permission_handler; Settings link), J11 data and storage
   (path_provider, connectivity_plus), J12 update required (package_info_plus, url_launcher + a minimum app version in
   `config`).
   **Server additions done 2026-12-14**: edit message (`edit`, own text messages within 1 h (48 h until 2026-12-27), "edited" by the time;
   Edit in the message menu puts the text in the composer), pin / archive (`chat-prefs`, kept on the account in
   `hello.me`; up to 5 pins on top; archived chats under "Archived (n)" with their own list; not match rooms), delete
   account J5 (`delete-account` with "DELETE"; the members' delete hook passes owned rooms to an admin or the longest
   member, archives empty ones, removes requests / push / stickers / receipts / resets / photo; messages stay as
   "Deleted account"; the same clean-up runs when the team deletes a member). Not built: "Download my data" (no API),
   folders, "Delete for me". **No bottom sheets** (owner, 2026-12-14): the one pop-up menu (`showOcMenu`,
   `MenuService`) serves messages, chat rows (lifted), the account button, members and languages; Forward is a page.
   **J4 report and I8 mentions done 2026-12-14**: Report opens a page (the message, why: selling tickets or tips ·
   abuse or hate · spam or scam · something else with a line; the server keeps `reason` and `note`), then "Thanks,
   we've got it" with Also block and Hide their messages in this room (this phone). "@" in shared rooms offers who
   wrote there and who is here now (members can't list a group's members); "@Name" shows in bold. Not built: the
   mentions feed and mention notifications (server).
   **J13, goal moment, J2 done 2026-12-14**: travel through the match (a bar in match rooms from kick-off to now with a
   dot per goal; "Reading from 58'" lists the room from that minute, minutes worked out from the goal / card rows and
   the kick-off; Live goes back); the goal moment (a new goal while in its room: crest, GOAL, who and when, the score,
   four reactions; not behind the spoiler shield; still for reduced motion); while you were away (away 20 min or more:
   a card on the list → matches with goals since, Jump to the first one or Read all, and the chats with news). The
   design's written summary of a match needs the server: the card says how many goals and messages instead.
   **J8, I5, I6 done 2026-12-14**: search in a chat (search button in the header; the messages on the phone plus 3
   older pages, as texts are encrypted on the server; "2 of 3", up / down, the word marked, the list from the result);
   saved messages (Save in the message menu; kept on this phone; Account → Saved messages with All · Messages ·
   Photos · Voice · Links); chat folders (`chat-folders`, on the account, ≤ 10; folder tabs after the filters; Move to
   folder in the row menu with New folder; hold a folder tab to rename / delete). The app's API is
   `https://api.avitburundi.com` by default (`OC_API_BASE=local` for a local server).
   **I2 and J1 done 2026-12-14** (owner's go-ahead): predictions (who wins: home · draw · away, open until kick-off,
   +10 when right, settled when read after full time; a poll card above the composer in match rooms; My predictions
   with the run, % right, points, best run and the last 20); my teams (Account → My teams: tiles with crests and a
   search; their matches sort first). Waiting: I1 follow a match (push), I3 bet slips (a partner feed), stories, calls,
   radio, streams (packages, media servers).
   **With the owner's packages (2026-12-14)**: C6 photos (+ → Photo library / Camera, the text as caption, shown at once
   from the phone's copy, then uploaded), C5 voice messages (mic in place of Send; recording bar with time, live
   waveform, delete, send; one player, play / pause in the bubble), C9 Save to phone (picture viewer; not where the room
   turned saving off), J6 permission primer / denied (`PermissionFlow.ensure`: primer once, then the phone; blocked →
   Open Settings), J12 update required (Chat settings → Mobile app: minimum version and store pages; checked at start),
   J11 data and storage (space used + Clear; photos, videos and documents each always / Wi-Fi only / never, else a button to download). Platform:
   iOS usage texts + permission_handler switches in the Podfile; Android INTERNET (release builds had none), microphone,
   notifications. **C7 / C7c / C8 done 2026-12-14**: one photo (library or camera) opens the editor:
   crop (Free · Square · 4:5 · 16:9, turn left / right), text in a pill, stickers (the team's from config, mine from
   `stickers`; + makes one from a photo; hold to remove), drawing in 6 colours with undo; move, pinch and turn texts and
   stickers; a caption; Send draws it again at full size (≤ 2048 px). Untouched photos go as they are. Several photos
   from the library go as an album (`batch`). Stickers as messages (owner, 2026-12-14): `sticker-send` (the team's or mine only;
   the same rules as text; forwarded and notified as "Sticker"), shown without a bubble in the app and on the website;
   the tray under the message bar (Recent · Match day · Mine), the smiley in the box opens it.
   **No guests in the app (owner, 2026-12-14):** the app requires an account. Removed: Welcome's "look around", the
   guest card and guest account menu on the chat list, guest-only branches; the live stream starts only after sign-in
   and stops on sign-out. The website keeps guests (the server still supports signed-out readers; the lounge's online
   strip still counts them as "+N guests"). Android build: `permission_handler` set to ^11.3.1 by the owner
   (`permission_handler_android` 12.1.0 builds with AGP 8.11). Still to do: deep links (needs the Apple team id and
   the Android signing key's fingerprint), push.
6. Larger new features only after the owner confirms them: stories, follow/predictions, calls, radio, streaming.

---

## 9. Rules for agents working on the app

1. Build from `8-v2-single-screens/`; check the style folders for each style. Never invent screens the design doesn't
   have without asking; if something is missing (a state, an error), follow the nearest screen's patterns.
2. Colours only through tokens; surfaces only through the style helper.
3. Copy comes from the screens (`SCREEN-TEXT.md`), but every string goes through the app's translation (the server
   sends texts in `config`; app-only strings need their own translations).
4. Check `docs/CHAT-MOBILE-API.md` before calling the API; try calls on `/docs` (Swagger).
5. Don't edit files in `design/mobile/screens/` (they are the approved design). If the design changes on claude.ai,
   download it again (section 11) instead of editing by hand.
6. **Foundations first** (section 7): search `lib/services/`, `lib/models/`, `lib/utils/`, `lib/ui/common/`, `lib/ui/widgets/common/`, `lib/ui/dialogs/`
   and `lib/ui/bottom_sheets/` before creating anything. Never add a
   component, helper, service or model without checking that one doesn't exist under another name. No copy-paste
   between features: extract it into the foundation. One source of truth per concept: one API client, one theme,
   one formatter per format, one model per thing. If you find duplication, flag it and propose merging it; don't add
   a third copy.
7. Every plan or task list starts with a **"Shared foundation"** phase; feature tasks name the foundation pieces they
   use.
8. Before finishing any task, check: foundation built or reused before the feature? Anything implemented twice? Do
   new feature files import shared pieces instead of defining their own? For server work: is every endpoint in
   Swagger with schemas, examples and error codes? Report any duplication you could not remove, and why.
9. Log every session in `docs/PROGRESS.md`.

---

## 10. Open questions for the owner

1. Where the Flutter project lives (proposal: `apps/mobile/` in this repo, outside the pnpm workspace), app id / bundle
   id, minimum iOS / Android versions. *(Owner said they will give the start
   instructions.)*
2. ~~Should a theme follow the back-office chat colours?~~ Yes: Navy (30 Dec 2026, 4.2)
3. Should the 5 board palettes become extra themes? (4.2)
4. Which ❌ features of section 6 are in the first release?
5. FCM for iOS too, or raw APNs tokens? (both work on the server)
6. Should the API foundation (7.3) be done before the app starts, or alongside step 0?

---

## 11. Re-downloading the design / regenerating the indexes

- The design lives in the claude.ai artifact above. To refresh: list its files (`project/…`), download every
  `project/*.dc.html` + `canvas.json` + `theme.css`, verify sha256, then sort them into the folders by
  `canvas.json → boards[file].page` (`v1`→1, `v2`→2, `glass`→3, `clay`→4, `soft`→5, `bold`→6, `aurora`→7,
  `single`→8; `*-Colours` files by their prefix), and rewrite `href="theme.css"` → `../theme.css` and links to a file in
  another folder → `../<folder>/<file>`.
- Then `cd design/mobile && python3 generate-index.py` rebuilds `SCREENS-INDEX.md`, `NAVIGATION.md`, `SCREEN-TEXT.md`.
- Known oddity in the design itself: the five `*-Colours` sheets of Glass/Clay/Soft/Bold/Aurora link to files such as
  `Soft-Account.dc.html` that do not exist in the artifact (dead links in the original).
