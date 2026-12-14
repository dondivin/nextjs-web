# Notifications of new chat messages

People who are signed in can get a notification on their phone or computer when a message arrives for them,
**even when the site is closed** — like WhatsApp. It uses the browsers' standard *Web Push*.

## What notifies whom

| Message | Who gets a notification |
|---|---|
| Private chat | The other person |
| Help chat — a member writes | Every **team account** that turned notifications on |
| Help chat — the team answers | The member |
| Group / channel | Its members, unless they **muted** that group (group info → *Mute notifications*) |
| A reply to your message (any room, also the lounge and match rooms) | You — even in a muted group |
| Lounge and match rooms otherwise | Nobody (too busy) |

Nobody is notified for a conversation they are looking at right now. Messages from the same conversation replace each
other (one notification per conversation). Tapping it opens that conversation.

The notification shows the sender (or the group) and the message text, like WhatsApp. Each person can switch the
text off (account panel → *Show the message text*): then it says only "New message". Photos show as "📷 Photo",
voice messages as "🎤 Voice message".

## For people using the chat

- A card in the room list offers it once (**Turn on** / **Not now** — shown again after two weeks), and the account
  panel has an on/off switch.
- The browser asks "Allow notifications?" the first time. If they refused, the switch explains how to allow it again.
- **Android, computers:** works in Chrome, Edge, Firefox, Samsung Internet, Safari on Mac.
- **iPhone / iPad (iOS 16.4+):** only when the site is added to the Home Screen (Share → *Add to Home Screen*) and
  opened from there — Apple's rule. The card and the switch say so on iPhone.
- Signing out turns notifications off on that device.

## Setting it up (server)

1. The package: `pnpm add web-push` (+ `pnpm add -D @types/web-push`).
2. A key pair (VAPID), once: `pnpm exec web-push generate-vapid-keys`, then in `.env` and on the hosting:
   ```
   VAPID_PUBLIC_KEY=…
   VAPID_PRIVATE_KEY=…        # secret — never commit it
   VAPID_SUBJECT=mailto:you@yourdomain   # optional
   ```
   Use the **same pair** everywhere the same database is used: subscriptions are made for one public key. Changing it
   later means everyone has to turn notifications on again.
3. Redeploy. Without the keys, notifications are off and the chat doesn't offer them.
4. Must be served over **https** (Render is). On `localhost` it works for testing too.

## Mobile app (native push)

The same notifications (same people, same text, same muted groups) also go to the mobile app's phones, through
`src/chat/push-native.ts`. Set up only the service(s) the app uses; nothing to install. Each one is offered to the app
(`GET /chat-api/config` → `push.native`) only when its settings are there.

| Service | When | Settings (in `.env` and on the hosting, all secret) |
|---|---|---|
| **Expo** | only for an app built with Expo (`expo-notifications`). The OddsClub app is Flutter, so it uses FCM + APNs below | `EXPO_ACCESS_TOKEN=…` (Expo → Access tokens), or `EXPO_PUSH=on` if the Expo project doesn't require one |
| **FCM** (Android) | app sends Firebase tokens itself | `FCM_SERVICE_ACCOUNT=` the service-account JSON from Firebase → Project settings → Service accounts (one line, or base64) |
| **Test** (development only) | try notifications without Firebase or Apple: never on in production | `PUSH_TEST=on` (ignored when `NODE_ENV=production`). The app subscribes with `kind: 'test'` and a token `test-<anything>`; the last 200 notifications are listed at `GET /docs/test-push?token=test-…` (only while the docs are on) |
| **APNs** (iOS) | app sends Apple device tokens itself | `APNS_KEY=` the `.p8` key (contents, or base64) · `APNS_KEY_ID` · `APNS_TEAM_ID` · `APNS_BUNDLE_ID` · `APNS_PRODUCTION=true` for App Store / TestFlight builds (leave out for development builds) |

- The app registers with `push-subscribe { native: { kind, token, platform }, locale }` and, before signing out,
  `push-unsubscribe { native: { kind, token } }` (see CHAT-MOBILE-API.md §8.7).
- Each notification carries `data: { room, id, url }`: `room` is the conversation as the app names it (`support`,
  `pm:<id>`, `g:<id>`, `sup:<id>`, `lounge`, a match id) → open that chat on tap. Android channel id: `messages`.
- A phone the service says is gone (Expo `DeviceNotRegistered`, FCM `UNREGISTERED`, Apple `410`) is forgotten. Apple's
  `BadDeviceToken` is **not**: it usually means `APNS_PRODUCTION` doesn't match the build, so check that setting.

## How it works (for developers)

| Part | File |
|---|---|
| Devices that asked (browser endpoint + keys, or phone `channel` + `token`; account, language) | `src/collections/chat/PushSubscriptions.ts` (`push-subscriptions`, server-only) |
| Settings per account (text on lock screen, muted groups) | `pushPreview` / `pushMuted` on `members` and `users` (hidden fields) |
| Who to notify + sending | `src/chat/push.ts` (`pushForMessage`, called after every saved message in `createMessage`) |
| Sending to phones (Expo / FCM / APNs) | `src/chat/push-native.ts` |
| API | `push-subscribe`, `push-unsubscribe`, `push-prefs` in `src/app/chat-api/[action]/route.ts` → `src/chat/service.ts` |
| Showing the notification, opening the conversation | `public/sw.js` (service worker) |
| Switch, card, mute, sign-out | `src/site/engine/chatBackend.ts` (search "Web Push") |

- "Looking at it right now" = a connected tab whose presence is that room; a hidden tab reports no room.
- The push content is encrypted for the device (the push services of Google / Apple / Mozilla can't read it). It is
  sent *after* the message is saved, in the background — it never slows the sender down.
- A device the browser says is gone (404 / 410) is removed automatically.
- The database snapshot (`pnpm data:export`) includes `push-subscriptions`; after a move with the same VAPID keys, the
  devices keep working.
