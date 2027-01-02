# Store forms: what to answer on Google Play and the App Store

For the person who fills in the Play Console and App Store Connect. The answers follow what the app and the server do on
30 December 2026, and must agree with the privacy policy (`apps/web/src/legal/privacy.ts`) and with
`apps/mobile/ios/Runner/PrivacyInfo.xcprivacy`. **When one of the four changes, change the others.**

The stores hold the developer responsible for these answers. Read them once before sending.

## 1. Before you start

1. Deploy the server and the website: the two pages below must open for anyone.
2. Back office → Settings → Site settings → **Who runs TalkBie**: the name (the same as the developer name on Google Play),
   the city and country, and an email for privacy questions. Until then the pages say the contact is coming, and Google
   refuses a policy without one. Somebody must read that mailbox: people also write there to have an account deleted.
3. Check that you agree with the Terms (`apps/api/src/seed/terms.ts`, or back office → Terms and agreements) and with what the policy promises: 13 as the minimum age, an answer within 30 days, a deletion within
   30 days, and telling people if something serious happens to their data. A lawyer should read it if you can.
4. Switch on the reviewers' sign-in and prepare its two accounts (§2).

| Page | Address |
|---|---|
| Privacy policy | `https://avitburundi.com/privacy` |
| Delete an account | `https://avitburundi.com/delete-account` |

Both open in the visitor's language. `/en/privacy` and `/fr/privacy` always give one language.

## 2. How reviewers sign in

Both stores ask for a sign-in that works at any time, and a reviewer cannot read a code sent by email. So the server can give
a few addresses a **code that never changes** (`apps/api/src/chat/review.ts`). They are ordinary members with no team rights.

**Switch it on**, in the server's `.env` (`/srv/oddsclub/shared/.env`), then restart the API:

```sh
REVIEW_EMAILS=review-play-<something>@avitburundi.com,review-apple-<something>@avitburundi.com
REVIEW_CODE=<6 digits you choose, not an easy one like 123456>
```

- The addresses need not exist: nothing is ever sent to them. Nobody else may have them, and put something hard to guess in them.
- One for each store: an account is on one main phone at a time, so two reviewers on one address would sign each other out.
- `sudo journalctl -u oddsclub-api | grep review` says ON, or OFF and why. Never the code.

**Prepare the accounts**: sign in to the app once with each address, choose a name, and let the two write to each other, so that a
reviewer finds a chat to look at. Do it again if a reviewer deletes the account while testing.

**Give the stores** (Play Console → App content → App access; App Store Connect → App Review Information), in English:

> Sign in with the email address review-…@avitburundi.com and the code ……. No email is sent for this address: type the code when
> the app asks for it. To try a private chat, open the chat with the other test account. TalkBie is a chat app: it has no
> payments, no gambling and no ads.

**Switch it off**: empty both lines and restart the API. Phones already signed in stay so until the account is deleted (back
office → Members). Google may check the app again at any later update, so it is simplest to leave it on.

**What it cannot do**: open another member's account, or an account that was given a role; wrong codes run out as for everyone.
The team cannot set it from the back office, on purpose. Never give reviewers a team account: it can read members' messages in
rooms that are not encrypted.

## 2b. For everyone: no betting in the app

Decided by the owner on 30 December 2026: TalkBie is a chat app for everyone, like WhatsApp; betting belongs to the website.
No odds, no bookmakers, no codes, no money, no 18+ notes (`apps/mobile/test/unit/for_everyone_test.dart` guards its texts).
Football is switched off too (`OcFeatures.matches`), so no text for the stores mentions it. In version 1.0.1 a search for a
team's name still opens a match with its odds: send the stores a newer version.

- **Minimum age 13** in the policy, the same as WhatsApp: many countries ask for a parent's consent below that age.
- **The team must not post** betting codes or bookmaker links in the app's rooms. The app does not stop the team.
- **The website has the same name and links to bookmakers.** A reviewer who opens its home page will see them. Another name or
  address for one of the two would be safer.

## 3. Google Play

### Store listing

| Field | Answer |
|---|---|
| Name | TalkBie |
| Short and full description, What's new | `apps/mobile/store/play/*.txt`, English and French |
| Category | **Communication**. "Social" also asks for a public page about child safety, which we do not have. |
| Contact email | Required and public |

The line about Google Translate is true only once `GOOGLE_TRANSLATE_KEY` is on the server. Without the key, take that line
out. GIFs are not mentioned: add them once `KLIPY_KEY` is set.

### App content

| Question | Answer |
|---|---|
| Ads | No |
| App access | Some parts are restricted: see §2 |
| Target audience | 13 and over. Do not tick an age group under 13: those have much stricter rules. |
| Gambling | No: no bets, odds, money or bookmaker links in the app (§2b). The website links to bookmakers, and the policy says so. |
| News app, health, financial features | No |
| Government app | No |

**Content rating questionnaire**: people can talk to each other and share pictures and videos; what they send is not
checked beforehand; they can share their location; they can block people and report messages; there are no purchases.

### Data safety

| Question | Answer |
|---|---|
| Does the app collect or share data? | Yes |
| Is all data encrypted in transit? | Yes |
| Can people create an account? | Yes, with an email address and a code |
| Account deletion address | `https://avitburundi.com/delete-account` |
| Can people ask for some data to be deleted without deleting the account? | Yes (by email, and in the app message by message) |

"Collected" means that it leaves the phone. End-to-end encrypted content does not count, but open rooms and the help chat
are not end-to-end encrypted, so messages and files are declared. Companies that only work for us do not count as "shared".

| Data type | Collected | Shared | Optional? | Why |
|---|---|---|---|---|
| Approximate location, precise location | Yes | No | Optional | App functionality |
| Name | Yes | No | Required | App functionality, account management |
| Email address | Yes | No | Required | App functionality, account management, security |
| User IDs (username, account number) | Yes | No | Required | App functionality, account management |
| Other personal info (words about you) | Yes | No | Optional | App functionality |
| Messages → Other in-app messages | Yes | No | Optional | App functionality |
| Photos, Videos | Yes | No | Optional | App functionality |
| Audio → Voice or sound recordings | Yes | No | Optional | App functionality |
| Files and docs | Yes | No | Optional | App functionality |
| App activity → Other user-generated content (stories, polls, stickers) | Yes | No | Optional | App functionality |
| App activity → Other actions (last online, read receipts, call list) | Yes | No | Required | App functionality |
| App info and performance → Diagnostics (Google ML Kit, when translating) | Yes | No | Optional | Analytics |
| Device or other IDs (device number, notification address, Firebase and ML Kit numbers) | Yes | No | Required | App functionality, security |

None of it is "processed ephemerally". Leave everything else unticked: contacts, calendar, SMS, call log, installed apps,
web history, health, payments, advertising ID.

**When `KLIPY_KEY` is set**, add: App activity → In-app search history, collected **and shared**, optional, app
functionality; and mark Device or other IDs as shared. The phone talks to KLIPY directly, so the safe answer is "shared".

**Maps** (unless `MAP_TILES_URL=off`): the phone loads the map around the person from the map service directly, so the safe answer for
approximate and precise location is "shared" too, optional, app functionality.

### Foreground services

Play asks for a description and a short video of each.

| Type | What to write | What the video shows |
|---|---|---|
| Microphone | Keeps the voice of a call going when the person leaves the app during a call they started or answered. A notification shows the call; it stops when the call ends. | Start a call, go to the home screen, the notification, come back, hang up |
| Media projection | Shares the screen with the people in a call, only after the person taps Share screen and accepts Android's question. A notification shows it; it stops with the sharing or the call. | In a call, tap Share screen, accept, stop sharing |

Location is used only while the app is open: there is no background location to declare.

## 4. App Store

Texts: `apps/mobile/store/apple/app_store.txt`. Category: Social Networking. Privacy policy address: as in §1.

### App Privacy

"Do you or your partners collect data from this app?" **Yes.** For every type below: purpose **App Functionality**, **linked**
to the person, **not** used for tracking.

| Apple's group | Types |
|---|---|
| Contact Info | Name, Email Address |
| Location | Precise Location |
| User Content | Emails or Text Messages, Photos or Videos, Audio Data, Customer Support, Other User Content |
| Identifiers | User ID, Device ID |
| Usage Data | Other Usage Data (last online, read receipts, call list) |

When `KLIPY_KEY` is set, add Search History (app functionality), here and in `PrivacyInfo.xcprivacy`.

### Other questions

- **Export compliance (encryption)**: the app uses encryption, including its own end-to-end encryption of chats, not only
  what iOS provides. Answer truthfully that it does. Apple may then ask for documents; it depends on the countries where the
  app is sold, so check Apple's current page or ask someone who knows export rules.
- **Age rating**: people can send each other messages, pictures and videos; no gambling, no purchases.
- **User-generated content**: Apple wants a way to report, to block and to reach you. TalkBie has all three (report a
  message, block a person, help chat).
- **Account deletion in the app**: Settings → Delete account.
- Apple's privacy file (`PrivacyInfo.xcprivacy`) is in the app and in the Share extension. It declares the settings shared
  between the two (`1C8F.1`) and the dates of our own shared files (`C617.1`).

## 5. What the server still keeps

The policy says these openly. Each could be changed.

- A message deleted for everyone disappears from the chat, but its content stays on the server.
- A person who deletes their own account leaves their help chat with the team on the server.
- On iPhone the phone's own backup may include the app's encrypted database (the policy says so). No message goes into it in plain text. The photos, videos, voice messages and documents of chats are left out since 2027-01-02; on Android the database and the sign-in too.

## 6. When to come back to this page

| Change | Also update |
|---|---|
| A new permission, service or company that receives data | the policy (both languages, and its date), §3, §4, `PrivacyInfo.xcprivacy` |
| `KLIPY_KEY` or `GOOGLE_TRANSLATE_KEY` set or removed | the store texts, §3, §4 |
| Football switched on (`OcFeatures.matches`) | the store texts; the policy and §3 (favourite teams and guesses are then collected) |
| Statistics, crash reports or ads added | all of it: the policy says there are none |
| How long something is kept | the policy's table |
