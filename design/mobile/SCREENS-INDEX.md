# OddsClub mobile — screen index (generated)

Generated from `screens/canvas.json` and the screen files by the script described in `docs/MOBILE-APP-DESIGN.md` §11. Paths are relative to `design/mobile/screens/`.

## Folders = the pages of the design canvas

| Folder | Canvas page | What is in it | Files |
|---|---|---|---|
| `1-v1-original/` | V1 · Original | First design: claret colours hard-coded, one screen per file. Superseded by V2 — reference only. | 182 |
| `2-v2-flat/` | V2 · Flat | V2 in the **Flat** style: one big board per group of screens (start, chat list, conversation…, 20 boards), each drawn once per **board palette** (5 rows: Tropical jewel, Deep ocean, Vintage harbour, Warm earth, Sunset), plus `V2-Colours` (the chat list in all 8 app themes). | 21 |
| `3-glass/` | Glass | Same flows in the **Glass** style (frosted layers over colour): 7 boards × 5 board palettes + `Glass-Colours` (8 app themes). | 8 |
| `4-clay/` | Clay | **Clay** style (soft, puffy, touchable): 7 boards × 5 board palettes + `Clay-Colours` (8 app themes). | 8 |
| `5-soft/` | Soft UI | **Soft UI** style (shapes pressed from the surface): 7 boards × 5 board palettes + `Soft-Colours` (8 app themes). | 8 |
| `6-bold/` | Bold | **Bold** style (`data-st="brutal"`: hard edges, solid shadows): 7 boards × 5 board palettes + `Bold-Colours` (8 app themes). | 8 |
| `7-aurora/` | Aurora | **Aurora** style (moving colour behind glass): 7 boards × 5 board palettes + `Aurora-Colours` (8 app themes). | 8 |
| `8-v2-single-screens/` | V2 single screens (to edit) | **The source to build from**: every V2 screen as its own file (390×844 phone), with the palette and style switchable. Codes A1…N2. | 182 |

## Start and account

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| A1 | Splash and connecting | `V2-Splash.dc.html` | `Splash.dc.html` | 390×844 | — |
| A2 | Chat unavailable | `V2-Unavailable.dc.html` | `Unavailable.dc.html` | 390×844 | Match-stats |
| A2n | Chat unavailable, no network | `V2-No-network.dc.html` | `No-network.dc.html` | 390×844 | Chat-list-offline |
| A3 | Welcome | `V2-Welcome.dc.html` | `Welcome.dc.html` | 390×844 | Create-account, Language, Sign-in |
| A4 | Sign in | `V2-Sign-in.dc.html` | `Sign-in.dc.html` | 390×844 | Chat-list, Create-account, Forgot-password, Welcome |
| A4e | Sign in, errors | `V2-Sign-in-error.dc.html` | `Sign-in-error.dc.html` | 390×844 | Chat-list, Forgot-password, Welcome |
| A5 | Create account | `V2-Create-account.dc.html` | `Create-account.dc.html` | 390×880 | House-rules, Pick-teams, Welcome |
| A5e | Create account, errors | `V2-Create-account-errors.dc.html` | `Create-account-errors.dc.html` | 390×940 | Welcome |
| A6 | Forgot password | `V2-Forgot-password.dc.html` | `Forgot-password.dc.html` | 390×844 | Reset-waiting, Sign-in |
| A7 | Reset status, waiting | `V2-Reset-waiting.dc.html` | `Reset-waiting.dc.html` | 390×844 | Help-chat, Sign-in |
| A7d | Reset status, declined | `V2-Reset-declined.dc.html` | `Reset-declined.dc.html` | 390×844 | Help-chat, Sign-in |
| A7x | Reset status, expired | `V2-Reset-expired.dc.html` | `Reset-expired.dc.html` | 390×844 | Forgot-password, Sign-in |
| A8 | New password | `V2-New-password.dc.html` | `New-password.dc.html` | 390×844 | Chat-list, Sign-in |
| A9 | House rules | `V2-House-rules.dc.html` | `House-rules.dc.html` | 390×844 | Create-account, Pick-teams |

## Chat list

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| B1 | Chat list | `V2-Chat-list.dc.html` | `Chat-list.dc.html` | 390×844 | Calls, Edit-profile, Lounge, Main, Photo-editor, Picture-viewer, Private-chat, Radio, Search, Watch |
| B1m | Chat list, Matches tab | `V2-Chat-list-matches.dc.html` | `Chat-list-matches.dc.html` | 390×844 | Calls, Chat-list, Edit-profile, Main, Radio, Search, Watch |
| B1l | Chat list, Live tab in dark | `V2-Chat-list-live-dark.dc.html` | `Chat-list-live-dark.dc.html` | 390×844 | Calls, Chat-list, Edit-profile, Main, Radio, Search, Watch |
| B1n | Chat list, nothing upcoming | `V2-Chat-list-empty.dc.html` | `Chat-list-empty.dc.html` | 390×844 | Calls, Chat-list, Edit-profile, Main, Pick-teams, Radio, Search, Watch |
| B1d | Chat list in dark | `V2-Chat-list-dark.dc.html` | `Chat-list-dark.dc.html` | 390×844 | Calls, Channel, Chat-list, Edit-profile, Group-chat, Main, Photo-editor, Picture-viewer, Private-chat, Radio, Search, Watch |
| B1g | Chat list as a guest | `V2-Chat-list-guest.dc.html` | `Chat-list-guest.dc.html` | 390×844 | Create-account, Edit-profile, Lounge, Main, Search, Sign-in |
| B1x | Chat list, offline with a cached copy | `V2-Chat-list-offline.dc.html` | `Chat-list-offline.dc.html` | 390×844 | Calls, Channel, Chat-list, Edit-profile, Group-chat, Main, Private-chat, Radio, Search, Watch |
| B2 | Search results | `V2-Search.dc.html` | `Search.dc.html` | 390×844 | Chat-list, Group-chat, Main, Person-ask-first, Person-wants-to-chat, Radio-player |
| B2h | Search, before typing | `V2-Search-start.dc.html` | `Search-start.dc.html` | 390×844 | Chat-list, Main, Person-ask-first, Search |
| B2n | Search, no results | `V2-Search-none.dc.html` | `Search-none.dc.html` | 390×844 | Chat-list, Search-start |
| B3 | Online now strip | `V2-Online-strip.dc.html` | `Online-strip.dc.html` | 390×150 | Private-chat |
| B4 | Chat requests and notifications card | `V2-Requests-on-list.dc.html` | `Requests-on-list.dc.html` | 390×844 | Calls, Channel, Chat-list, Edit-profile, Group-chat, Main, Notification-settings, Private-chat, Radio, Requests-received, Search, Watch |
| B5 | Notifications card | `V2-Notifications-card.dc.html` | `Notifications-card.dc.html` | 390×190 | Permission-primer |
| B6 | Row actions, long-press | `V2-Row-actions.dc.html` | `Row-actions.dc.html` | 390×844 | Confirm-leave, Group-chat |

## Conversation

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| C1 | Conversation, live match room | `V2-Main.dc.html` | `Main.dc.html` | 390×844 | Chat-list, Follow-match, Goal-moment, Photo-picker, Voice-recorder |
| C1x | Match room in light | `V2-Match-room-light.dc.html` | `Match-room-light.dc.html` | 390×844 | Chat-list, Follow-match, Photo-picker, Voice-recorder |
| C1u | Match room before kick-off | `V2-Match-room-before.dc.html` | `Match-room-before.dc.html` | 390×844 | Chat-list, Follow-match, Photo-picker, Voice-recorder |
| C1l | Conversation, The Lounge | `V2-Lounge.dc.html` | `Lounge.dc.html` | 390×844 | Chat-list, Group-info, Photo-picker, Voice-recorder |
| C1p | Conversation, private chat | `V2-Private-chat.dc.html` | `Private-chat.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C1g | Conversation, group | `V2-Group-chat.dc.html` | `Group-chat.dc.html` | 390×844 | Chat-list, Group-call-grid, Group-info, Photo-picker, Voice-recorder |
| C1c | Conversation, channel | `V2-Channel.dc.html` | `Channel.dc.html` | 390×844 | Chat-list, Notification-settings |
| C1h | Conversation, help chat | `V2-Help-chat.dc.html` | `Help-chat.dc.html` | 390×844 | Chat-list, Photo-picker, Voice-recorder |
| C1e | Conversation, empty | `V2-Empty-chat.dc.html` | `Empty-chat.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C1s | Conversation, sending states | `V2-Sending-states.dc.html` | `Sending-states.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C1m | Conversation, picture and media states | `V2-Media-states.dc.html` | `Media-states.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C2 | Message menu | `V2-Message-menu.dc.html` | `Message-menu.dc.html` | 390×844 | Forward, Reply-bar, Report-message, Saved-messages, Translated |
| C2m | Message menu, my own message | `V2-Message-menu-mine.dc.html` | `Message-menu-mine.dc.html` | 390×844 | — |
| C3 | Reply bar | `V2-Reply-bar.dc.html` | `Reply-bar.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C4 | Composer states | `V2-Composer.dc.html` | `Composer.dc.html` | 390×850 | Private-chat |
| C5 | Voice recorder | `V2-Voice-recorder.dc.html` | `Voice-recorder.dc.html` | 390×844 | Chat-list, Private-chat, Video-call, Voice-call, Voice-uploading |
| C5u | Voice message uploading | `V2-Voice-uploading.dc.html` | `Voice-uploading.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C6 | Photo picker | `V2-Photo-picker.dc.html` | `Photo-picker.dc.html` | 390×844 | Album-uploading |
| C6a | Album uploading in the chat | `V2-Album-uploading.dc.html` | `Album-uploading.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| C7 | Photo editor, draw and stickers | `V2-Photo-editor.dc.html` | `Photo-editor.dc.html` | 390×844 | Album-uploading, Photo-picker |
| C7c | Photo editor, crop | `V2-Photo-crop.dc.html` | `Photo-crop.dc.html` | 390×844 | Photo-editor |
| C8 | Sticker tray | `V2-Sticker-tray.dc.html` | `Sticker-tray.dc.html` | 390×844 | Chat-list, Video-call, Voice-call |
| C9 | Picture viewer | `V2-Picture-viewer.dc.html` | `Picture-viewer.dc.html` | 390×844 | Confirm-delete, Forward, Private-chat, Reply-bar, Saved-messages |
| C10 | Forward to | `V2-Forward.dc.html` | `Forward.dc.html` | 390×844 | Chat-list |
| C11 | Match header and events | `V2-Match-events.dc.html` | `Match-events.dc.html` | 390×850 | Chat-list, Follow-match |
| C11g | Goal moment | `V2-Goal-moment.dc.html` | `Goal-moment.dc.html` | 390×844 | Chat-list, Follow-match, Main |
| C12 | Match stats | `V2-Match-stats.dc.html` | `Match-stats.dc.html` | 390×844 | Main |
| C12l | Match line-ups | `V2-Match-lineups.dc.html` | `Match-lineups.dc.html` | 390×844 | Main |
| C12t | Match timeline | `V2-Match-timeline.dc.html` | `Match-timeline.dc.html` | 390×844 | Main |
| C12o | Match odds, finished | `V2-Match-odds.dc.html` | `Match-odds.dc.html` | 390×844 | Main |
| C13 | Join gate in a group | `V2-Join-gate.dc.html` | `Join-gate.dc.html` | 390×844 | Chat-list, Join-questions |
| C13a | Every gate that replaces the composer | `V2-All-gates.dc.html` | `All-gates.dc.html` | 390×1385 | Confirm-block, Join-gate, Join-questions, Notification-settings, Send-request, Take-a-break |
| C13w | Private chat waiting for an answer | `V2-Chat-waiting.dc.html` | `Chat-waiting.dc.html` | 390×844 | Chat-list, Requests-sent |
| C13m | Group you can’t read yet | `V2-Members-only.dc.html` | `Members-only.dc.html` | 390×844 | Chat-list, Join-questions |
| C14 | Message info | `V2-Message-info.dc.html` | `Message-info.dc.html` | 390×844 | Group-chat |

## People

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| D1 | Person card, ask first | `V2-Person-ask-first.dc.html` | `Person-ask-first.dc.html` | 390×844 | Chat-list, Report-message, Send-request |
| D1t | Person card, the team | `V2-Person-team.dc.html` | `Person-team.dc.html` | 390×844 | Chat-list, Help-chat, Report-message |
| D1c | Person card, chatting | `V2-Person-chatting.dc.html` | `Person-chatting.dc.html` | 390×844 | Chat-list, Confirm-block, Private-chat, Report-message, Shared-media, Video-call, Voice-call |
| D1s | Person card, request sent | `V2-Person-request-sent.dc.html` | `Person-request-sent.dc.html` | 390×844 | Chat-list, Report-message, Requests-sent |
| D1r | Person card, wants to chat | `V2-Person-wants-to-chat.dc.html` | `Person-wants-to-chat.dc.html` | 390×844 | Chat-list, Private-chat, Report-message, Requests-received |
| D1b | Person card, blocked | `V2-Person-blocked.dc.html` | `Person-blocked.dc.html` | 390×844 | Chat-list, Confirm-block, Report-message |
| D1a | Person card, the other relations | `V2-Person-all-relations.dc.html` | `Person-all-relations.dc.html` | 390×1010 | Person-ask-first |
| D2 | Send a chat request | `V2-Send-request.dc.html` | `Send-request.dc.html` | 390×844 | Chat-waiting |
| D3 | Requests, received | `V2-Requests-received.dc.html` | `Requests-received.dc.html` | 390×844 | Chat-list |
| D3s | Requests, sent | `V2-Requests-sent.dc.html` | `Requests-sent.dc.html` | 390×844 | Chat-list |
| D3b | Blocked people | `V2-Blocked-people.dc.html` | `Blocked-people.dc.html` | 390×844 | Account |

## Groups and channels

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| E1 | Group info | `V2-Group-info.dc.html` | `Group-info.dc.html` | 390×1250 | Confirm-leave, Group-call-grid, Group-chat, Invite-people, Report-message, Room-members, Room-settings, Search-in-chat, Shared-media |
| E2 | Join a group, rules and questions | `V2-Join-questions.dc.html` | `Join-questions.dc.html` | 390×844 | Chat-waiting, Members-only |
| E3 | Create a group or channel | `V2-Create-room.dc.html` | `Create-room.dc.html` | 390×1620 | Chat-list, Group-chat |
| E4 | Room settings | `V2-Room-settings.dc.html` | `Room-settings.dc.html` | 390×2080 | Delete-room, Group-info, Join-questions |
| E5 | Members and requests | `V2-Room-members.dc.html` | `Room-members.dc.html` | 390×1120 | Group-info, Invite-people |
| E6 | Invite people | `V2-Invite-people.dc.html` | `Invite-people.dc.html` | 390×844 | Group-info, Invite-link |
| E7 | Invite link | `V2-Invite-link.dc.html` | `Invite-link.dc.html` | 390×844 | Invite-people |
| E8 | Join by link | `V2-Join-by-link.dc.html` | `Join-by-link.dc.html` | 390×844 | Chat-list, Join-questions |
| E8x | Invite link that doesn’t work | `V2-Link-broken.dc.html` | `Link-broken.dc.html` | 390×844 | Chat-list, Search |
| E9 | Archive or delete a room | `V2-Delete-room.dc.html` | `Delete-room.dc.html` | 390×844 | Chat-list, Confirm-delete, Room-settings |

## Me and settings

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| F1 | Account | `V2-Account.dc.html` | `Account.dc.html` | 390×1370 | Blocked-people, Bubbles, Chat-list, Data-storage, Edit-profile, Help-chat, Language, Notification-settings, Photo-picker, Security, Shared-media, Take-a-break, Theme, Welcome, Who-can-call, Who-can-message |
| F2 | Edit profile | `V2-Edit-profile.dc.html` | `Edit-profile.dc.html` | 390×844 | Account, Pick-teams |
| F3 | Who can message me | `V2-Who-can-message.dc.html` | `Who-can-message.dc.html` | 390×844 | Account |
| F4 | Notifications | `V2-Notification-settings.dc.html` | `Notification-settings.dc.html` | 390×844 | Account |
| F5 | Appearance, theme | `V2-Theme.dc.html` | `Theme.dc.html` | 390×930 | Account |
| F6 | Appearance, bubbles | `V2-Bubbles.dc.html` | `Bubbles.dc.html` | 390×850 | Theme, Wallpaper |
| F7 | Appearance, wallpaper | `V2-Wallpaper.dc.html` | `Wallpaper.dc.html` | 390×900 | Bubbles, Font |
| F8 | Appearance, font | `V2-Font.dc.html` | `Font.dc.html` | 390×880 | Account, Wallpaper |
| F9 | Language | `V2-Language.dc.html` | `Language.dc.html` | 390×844 | Account |

## Foundations and shared

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| G1 | Confirm, leave group | `V2-Confirm-leave.dc.html` | `Confirm-leave.dc.html` | 390×844 | Chat-list, Group-chat |
| G1d | Confirm, delete message | `V2-Confirm-delete.dc.html` | `Confirm-delete.dc.html` | 390×844 | Private-chat |
| G1b | Confirm, block | `V2-Confirm-block.dc.html` | `Confirm-block.dc.html` | 390×844 | Person-blocked, Person-chatting |
| G2 | Toasts | `V2-Toasts.dc.html` | `Toasts.dc.html` | 390×580 | — |
| G3 | Avatars | `V2-Avatars.dc.html` | `Avatars.dc.html` | 390×980 | — |
| G4 | Skeletons | `V2-Skeletons.dc.html` | `Skeletons.dc.html` | 390×844 | Calls, Chat-list, Main, Radio, Watch |
| G4e | Empty states | `V2-Empty-states.dc.html` | `Empty-states.dc.html` | 390×750 | — |
| G5 | Foundations | `V2-Foundations.dc.html` | `Foundations.dc.html` | 1400×930 | Theme |

## Team

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| H1 | Team inbox | `V2-Team-inbox.dc.html` | `Team-inbox.dc.html` | 390×844 | Help-thread-team |
| H2 | Moderation on a message | `V2-Moderation.dc.html` | `Moderation.dc.html` | 390×844 | — |
| H2t | Help chat, seen by the team | `V2-Help-thread-team.dc.html` | `Help-thread-team.dc.html` | 390×844 | Chat-list, Person-chatting, Photo-picker |

## Proposed in the doc

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| I1 | Follow a match | `V2-Follow-match.dc.html` | `Follow-match.dc.html` | 390×844 | Main |
| I2 | Prediction poll | `V2-Prediction-poll.dc.html` | `Prediction-poll.dc.html` | 390×844 | Chat-list, Photo-picker, Voice-recorder |
| I2s | My predictions | `V2-Prediction-streak.dc.html` | `Prediction-streak.dc.html` | 390×880 | Account |
| I3 | Bet slip card in a chat | `V2-Bet-slip.dc.html` | `Bet-slip.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| I4 | Live score on the lock screen | `V2-Lock-screen.dc.html` | `Lock-screen.dc.html` | 390×844 | — |
| I5 | Saved messages | `V2-Saved-messages.dc.html` | `Saved-messages.dc.html` | 390×844 | Account, Search-in-chat |
| I6 | Folders and pinned chats | `V2-Folders.dc.html` | `Folders.dc.html` | 390×844 | Calls, Chat-list, Group-chat, Main, Private-chat, Radio, Watch |
| I7 | Take a break | `V2-Take-a-break.dc.html` | `Take-a-break.dc.html` | 390×960 | Account, Break-on |
| I7o | Chat list during a break | `V2-Break-on.dc.html` | `Break-on.dc.html` | 390×844 | Calls, Chat-list, Main, Radio, Watch |
| I8 | Mentions | `V2-Mentions.dc.html` | `Mentions.dc.html` | 390×844 | Chat-list, Group-chat, Lounge, Main |
| I8c | Mention someone while typing | `V2-Mention-picker.dc.html` | `Mention-picker.dc.html` | 390×844 | Chat-list, Video-call, Voice-call |

## What the doc forgot

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| J1 | Choose your teams | `V2-Pick-teams.dc.html` | `Pick-teams.dc.html` | 390×844 | Chat-list, Create-account |
| J2 | While you were away | `V2-Catch-up.dc.html` | `Catch-up.dc.html` | 390×844 | Chat-list, Main, Minute-jump |
| J3 | Spoiler shield | `V2-Spoiler-shield.dc.html` | `Spoiler-shield.dc.html` | 390×844 | Chat-list, Photo-picker, Room-settings, Voice-recorder |
| J4 | Report a message | `V2-Report-message.dc.html` | `Report-message.dc.html` | 390×844 | Report-sent |
| J4d | Report sent | `V2-Report-sent.dc.html` | `Report-sent.dc.html` | 390×844 | Chat-list, Main |
| J5 | Delete account | `V2-Delete-account.dc.html` | `Delete-account.dc.html` | 390×880 | Security, Take-a-break, Welcome |
| J6 | Before asking for permission | `V2-Permission-primer.dc.html` | `Permission-primer.dc.html` | 390×844 | Chat-list, Notification-settings |
| J6d | Permission was refused | `V2-Permission-denied.dc.html` | `Permission-denied.dc.html` | 390×844 | Chat-list, Private-chat |
| J7 | Shared photos and voice | `V2-Shared-media.dc.html` | `Shared-media.dc.html` | 390×844 | Person-chatting |
| J8 | Search in a chat | `V2-Search-in-chat.dc.html` | `Search-in-chat.dc.html` | 390×844 | Chat-list |
| J9 | Messages translated in place | `V2-Translated.dc.html` | `Translated.dc.html` | 390×844 | Chat-list, Language, Photo-picker, Voice-recorder |
| J10 | Security | `V2-Security.dc.html` | `Security.dc.html` | 390×890 | Account, Blocked-people, Delete-account |
| J11 | Data and storage | `V2-Data-storage.dc.html` | `Data-storage.dc.html` | 390×844 | Account |
| J12 | Update needed | `V2-Update-required.dc.html` | `Update-required.dc.html` | 390×844 | — |
| J13 | Travel through the match | `V2-Minute-jump.dc.html` | `Minute-jump.dc.html` | 390×844 | Main |
| J14 | Share my profile | `V2-Share-profile.dc.html` | `Share-profile.dc.html` | 390×844 | Account |

## Calls and screen sharing

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| K1 | Incoming video call | `V2-Call-incoming.dc.html` | `Call-incoming.dc.html` | 390×844 | Calls, Main, Private-chat, Video-call |
| K2 | Incoming call while chatting | `V2-Call-incoming-banner.dc.html` | `Call-incoming-banner.dc.html` | 390×844 | Calls, Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| K3 | Calling, before they answer | `V2-Call-ringing.dc.html` | `Call-ringing.dc.html` | 390×844 | Call-no-answer |
| K3v | Voice call, ringing | `V2-Voice-ringing.dc.html` | `Voice-ringing.dc.html` | 390×844 | Call-no-answer, Video-call |
| K4 | Voice call | `V2-Voice-call.dc.html` | `Voice-call.dc.html` | 390×844 | Call-ended, Call-picture-in-picture, Main, Video-call |
| K5 | Video call | `V2-Video-call.dc.html` | `Video-call.dc.html` | 390×844 | Call-add-people, Call-ended, Call-options, Call-picture-in-picture, Main |
| K6 | Call options | `V2-Call-options.dc.html` | `Call-options.dc.html` | 390×844 | Call-add-people, Call-picture-in-picture, Share-screen-start, Watch-along-call |
| K6p | Add people to the call | `V2-Call-add-people.dc.html` | `Call-add-people.dc.html` | 390×844 | Group-call-grid, Video-call |
| K7 | Watch-along call with the live score | `V2-Watch-along-call.dc.html` | `Watch-along-call.dc.html` | 390×844 | Call-ended, Main |
| K7s | Group call, six people | `V2-Group-call-grid.dc.html` | `Group-call-grid.dc.html` | 390×844 | Call-add-people, Call-ended, Call-options, Group-chat, Share-screen-start |
| K8 | Check yourself before joining | `V2-Call-lobby.dc.html` | `Call-lobby.dc.html` | 390×844 | Group-call-grid, Group-chat |
| K9 | Share your screen | `V2-Share-screen-start.dc.html` | `Share-screen-start.dc.html` | 390×844 | Sharing-my-screen |
| K10 | You’re sharing, inside the call | `V2-Sharing-my-screen.dc.html` | `Sharing-my-screen.dc.html` | 390×844 | Call-ended, Video-call |
| K10o | Sharing while you use the app | `V2-Sharing-over-apps.dc.html` | `Sharing-over-apps.dc.html` | 390×844 | Sharing-my-screen |
| K11 | Watching someone’s screen | `V2-Watching-shared-screen.dc.html` | `Watching-shared-screen.dc.html` | 390×844 | Call-ended, Video-call, Watching-landscape |
| K11l | Watching full screen, phone turned | `V2-Watching-landscape.dc.html` | `Watching-landscape.dc.html` | 844×390 | Call-ended |
| K12 | Keep chatting during a call | `V2-Call-picture-in-picture.dc.html` | `Call-picture-in-picture.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| K13 | Weak connection | `V2-Call-weak-connection.dc.html` | `Call-weak-connection.dc.html` | 390×844 | Call-ended |
| K13e | Call ended | `V2-Call-ended.dc.html` | `Call-ended.dc.html` | 390×844 | Private-chat, Video-call |
| K13n | No answer | `V2-Call-no-answer.dc.html` | `Call-no-answer.dc.html` | 390×844 | Calls, Private-chat, Voice-recorder, Voice-ringing |
| K14 | Calls | `V2-Calls.dc.html` | `Calls.dc.html` | 390×844 | Call-add-people, Chat-list, Main, Radio, Video-call, Watch-along-call, Watch |
| K15 | Calls in a conversation | `V2-Calls-in-chat.dc.html` | `Calls-in-chat.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder, Voice-ringing, Watch-along-call |
| K16 | Who can call me | `V2-Who-can-call.dc.html` | `Who-can-call.dc.html` | 390×844 | Account |

## Radio

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| L1 | Radio | `V2-Radio.dc.html` | `Radio.dc.html` | 390×844 | Calls, Chat-list, Main, Match-commentary, Radio-player, Watch |
| L2 | Radio player | `V2-Radio-player.dc.html` | `Radio-player.dc.html` | 390×844 | Listen-together, Radio-mini-player, Radio-options, Radio |
| L3 | Match commentary | `V2-Match-commentary.dc.html` | `Match-commentary.dc.html` | 390×844 | Radio-player |
| L4 | Listening together | `V2-Listen-together.dc.html` | `Listen-together.dc.html` | 390×844 | Chat-list, Photo-picker, Video-call, Voice-call, Voice-recorder |
| L5 | Radio options | `V2-Radio-options.dc.html` | `Radio-options.dc.html` | 390×844 | Listen-together, Radio-guide, Station-shared |
| L6 | Programme guide | `V2-Radio-guide.dc.html` | `Radio-guide.dc.html` | 390×844 | Radio-player |
| L7 | Find a station | `V2-Radio-browse.dc.html` | `Radio-browse.dc.html` | 390×844 | Radio-player, Radio |
| L8 | Radio playing while you chat | `V2-Radio-mini-player.dc.html` | `Radio-mini-player.dc.html` | 390×844 | Calls, Chat-list, Main, Radio-player, Radio, Watch |
| L8c | Radio playing inside a chat | `V2-Radio-in-a-chat.dc.html` | `Radio-in-a-chat.dc.html` | 390×844 | Chat-list, Photo-picker, Radio-player, Video-call, Voice-call, Voice-recorder |
| L9 | A station shared in a chat | `V2-Station-shared.dc.html` | `Station-shared.dc.html` | 390×844 | Chat-list, Photo-picker, Radio-player, Video-call, Voice-call, Voice-recorder |
| L10 | Radio on the lock screen | `V2-Radio-lock-screen.dc.html` | `Radio-lock-screen.dc.html` | 390×844 | — |
| L11 | Radio states | `V2-Radio-states.dc.html` | `Radio-states.dc.html` | 390×890 | — |
| L12 | Shows to hear again | `V2-Radio-replays.dc.html` | `Radio-replays.dc.html` | 390×844 | Radio-player, Radio |

## Watch and streaming

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| M1 | Watch | `V2-Watch.dc.html` | `Watch.dc.html` | 390×844 | Calls, Chat-list, Live-stream, Main, Radio |
| M2 | Live stream with chat | `V2-Live-stream.dc.html` | `Live-stream.dc.html` | 390×844 | Live-stream-landscape, Photo-picker, Watch |
| M3 | Live stream, full screen | `V2-Live-stream-landscape.dc.html` | `Live-stream-landscape.dc.html` | 844×390 | Live-stream, Main |
| M4 | Stream options | `V2-Stream-options.dc.html` | `Stream-options.dc.html` | 390×844 | Stream-cast, Watch-along-call |
| M5 | Before a stream starts | `V2-Stream-upcoming.dc.html` | `Stream-upcoming.dc.html` | 390×844 | Match-room-before |
| M6 | Set up a stream | `V2-Go-live-setup.dc.html` | `Go-live-setup.dc.html` | 390×844 | Going-live-host, Watch |
| M7 | You’re live | `V2-Going-live-host.dc.html` | `Going-live-host.dc.html` | 390×844 | Stream-summary |
| M8 | After your stream | `V2-Stream-summary.dc.html` | `Stream-summary.dc.html` | 390×930 | Stream-replay, Watch |
| M9 | When a stream can’t play | `V2-Stream-unavailable.dc.html` | `Stream-unavailable.dc.html` | 390×935 | House-rules, Join-questions, Radio-player, Stream-replay, Stream-weak-connection |
| M10 | Keep watching while you chat | `V2-Stream-picture-in-picture.dc.html` | `Stream-picture-in-picture.dc.html` | 390×844 | Chat-list, Live-stream, Photo-picker, Video-call, Voice-call, Voice-recorder |
| M11 | Watch again, with the big moments | `V2-Stream-replay.dc.html` | `Stream-replay.dc.html` | 390×844 | Watch |
| M12 | Play on another screen | `V2-Stream-cast.dc.html` | `Stream-cast.dc.html` | 390×844 | Watch |
| M13 | Stream on a weak connection | `V2-Stream-weak-connection.dc.html` | `Stream-weak-connection.dc.html` | 390×844 | Radio-player |

## Motion guide

| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |
|---|---|---|---|---|---|
| N1 | Motion guide | `V2-Motion-guide.dc.html` | `Motion-guide.dc.html` | 1400×1000 | — |
| N2 | Gestures and haptics | `V2-Gestures.dc.html` | `Gestures.dc.html` | 1400×810 | — |

## V2 · Flat boards (`2-v2-flat/`)

| Board | File | Size |
|---|---|---|
| V2 · Start and account | `V2-Pal-a1.dc.html` | 6640×6060 |
| V2 · Chat list | `V2-Pal-b1.dc.html` | 6640×5580 |
| V2 · Conversation (1 of 4) | `V2-Pal-c1.dc.html` | 7580×5610 |
| V2 · Conversation (2 of 4) | `V2-Pal-c2.dc.html` | 7580×5610 |
| V2 · Conversation (3 of 4) | `V2-Pal-c3.dc.html` | 1000×5580 |
| V2 · Conversation (4 of 4) | `V2-Pal-cT.dc.html` | 2410×1909 |
| V2 · People | `V2-Pal-d1.dc.html` | 5230×6410 |
| V2 · Groups and channels (1 of 2) | `V2-Pal-e1.dc.html` | 3820×7610 |
| V2 · Groups and channels (2 of 2) | `V2-Pal-eT.dc.html` | 2410×4368 |
| V2 · Me and settings (1 of 2) | `V2-Pal-f1.dc.html` | 3820×6010 |
| V2 · Me and settings (2 of 2) | `V2-Pal-fT.dc.html` | 2410×1894 |
| V2 · Foundations and shared | `V2-Pal-g1.dc.html` | 4830×6260 |
| V2 · Team | `V2-Pal-h1.dc.html` | 1470×5580 |
| V2 · Proposed in the doc | `V2-Pal-i1.dc.html` | 5230×6160 |
| V2 · What the doc forgot | `V2-Pal-j1.dc.html` | 7580×5810 |
| V2 · Calls and screen sharing (1 of 2) | `V2-Pal-k1.dc.html` | 7110×5580 |
| V2 · Calls and screen sharing (2 of 2) | `V2-Pal-k2.dc.html` | 4274×5580 |
| V2 · Radio | `V2-Pal-l1.dc.html` | 6170×5810 |
| V2 · Watch and streaming | `V2-Pal-m1.dc.html` | 6624×6035 |
| V2 · Motion guide | `V2-Pal-n1.dc.html` | 3020×6360 |
| All 8 palettes side by side | `V2-Colours.dc.html` | — |

## Glass boards (`3-glass/`)

| Board | File | Size |
|---|---|---|
| Glass · Start | `Glass-Pal-1.dc.html` | 1470×5580 |
| Glass · Chats and stories | `Glass-Pal-2.dc.html` | 3350×5580 |
| Glass · Matches | `Glass-Pal-3.dc.html` | 1000×5580 |
| Glass · People and groups | `Glass-Pal-4.dc.html` | 1000×5580 |
| Glass · Calls | `Glass-Pal-5.dc.html` | 1470×5580 |
| Glass · Radio and watch | `Glass-Pal-6.dc.html` | 1000×5580 |
| Glass · Me and settings | `Glass-Pal-7.dc.html` | 1470×6010 |
| All 8 palettes side by side | `Glass-Colours.dc.html` | — |

## Clay boards (`4-clay/`)

| Board | File | Size |
|---|---|---|
| Clay · Start | `Clay-Pal-1.dc.html` | 1470×5580 |
| Clay · Chats and stories | `Clay-Pal-2.dc.html` | 3350×5580 |
| Clay · Matches | `Clay-Pal-3.dc.html` | 1000×5580 |
| Clay · People and groups | `Clay-Pal-4.dc.html` | 1000×5580 |
| Clay · Calls | `Clay-Pal-5.dc.html` | 1470×5580 |
| Clay · Radio and watch | `Clay-Pal-6.dc.html` | 1000×5580 |
| Clay · Me and settings | `Clay-Pal-7.dc.html` | 1470×6010 |
| All 8 palettes side by side | `Clay-Colours.dc.html` | — |

## Soft UI boards (`5-soft/`)

| Board | File | Size |
|---|---|---|
| Soft UI · Start | `Soft-Pal-1.dc.html` | 1470×5580 |
| Soft UI · Chats and stories | `Soft-Pal-2.dc.html` | 3350×5580 |
| Soft UI · Matches | `Soft-Pal-3.dc.html` | 1000×5580 |
| Soft UI · People and groups | `Soft-Pal-4.dc.html` | 1000×5580 |
| Soft UI · Calls | `Soft-Pal-5.dc.html` | 1470×5580 |
| Soft UI · Radio and watch | `Soft-Pal-6.dc.html` | 1000×5580 |
| Soft UI · Me and settings | `Soft-Pal-7.dc.html` | 1470×6010 |
| All 8 palettes side by side | `Soft-Colours.dc.html` | — |

## Bold boards (`6-bold/`)

| Board | File | Size |
|---|---|---|
| Bold · Start | `Bold-Pal-1.dc.html` | 1470×5580 |
| Bold · Chats and stories | `Bold-Pal-2.dc.html` | 3350×5580 |
| Bold · Matches | `Bold-Pal-3.dc.html` | 1000×5580 |
| Bold · People and groups | `Bold-Pal-4.dc.html` | 1000×5580 |
| Bold · Calls | `Bold-Pal-5.dc.html` | 1470×5580 |
| Bold · Radio and watch | `Bold-Pal-6.dc.html` | 1000×5580 |
| Bold · Me and settings | `Bold-Pal-7.dc.html` | 1470×6010 |
| All 8 palettes side by side | `Bold-Colours.dc.html` | — |

## Aurora boards (`7-aurora/`)

| Board | File | Size |
|---|---|---|
| Aurora · Start | `Aurora-Pal-1.dc.html` | 1470×5580 |
| Aurora · Chats and stories | `Aurora-Pal-2.dc.html` | 3350×5580 |
| Aurora · Matches | `Aurora-Pal-3.dc.html` | 1000×5580 |
| Aurora · People and groups | `Aurora-Pal-4.dc.html` | 1000×5580 |
| Aurora · Calls | `Aurora-Pal-5.dc.html` | 1470×5580 |
| Aurora · Radio and watch | `Aurora-Pal-6.dc.html` | 1000×5580 |
| Aurora · Me and settings | `Aurora-Pal-7.dc.html` | 1470×6010 |
| All 8 palettes side by side | `Aurora-Colours.dc.html` | — |

## V1 boards (`1-v1-original/`)

Same codes and names as V2 (V1 file = V2 file without `V2-`). Titles:

- `Splash.dc.html` — A1 Splash and connecting
- `Unavailable.dc.html` — A2 Chat unavailable
- `No-network.dc.html` — A2n Chat unavailable, no network
- `Welcome.dc.html` — A3 Welcome
- `Sign-in.dc.html` — A4 Sign in
- `Sign-in-error.dc.html` — A4e Sign in, errors
- `Create-account.dc.html` — A5 Create account
- `Create-account-errors.dc.html` — A5e Create account, errors
- `Forgot-password.dc.html` — A6 Forgot password
- `Reset-waiting.dc.html` — A7 Reset status, waiting
- `Reset-declined.dc.html` — A7d Reset status, declined
- `Reset-expired.dc.html` — A7x Reset status, expired
- `New-password.dc.html` — A8 New password
- `House-rules.dc.html` — A9 House rules
- `Chat-list.dc.html` — B1 Chat list
- `Chat-list-matches.dc.html` — B1m Chat list, Matches tab
- `Chat-list-live-dark.dc.html` — B1l Chat list, Live tab in dark
- `Chat-list-empty.dc.html` — B1n Chat list, nothing upcoming
- `Chat-list-dark.dc.html` — B1d Chat list in dark
- `Chat-list-guest.dc.html` — B1g Chat list as a guest
- `Chat-list-offline.dc.html` — B1x Chat list, offline with a cached copy
- `Search.dc.html` — B2 Search results
- `Search-start.dc.html` — B2h Search, before typing
- `Search-none.dc.html` — B2n Search, no results
- `Online-strip.dc.html` — B3 Online now strip
- `Requests-on-list.dc.html` — B4 Chat requests and notifications card
- `Notifications-card.dc.html` — B5 Notifications card
- `Row-actions.dc.html` — B6 Row actions, long-press (new)
- `Main.dc.html` — C1 Conversation, live match room
- `Match-room-light.dc.html` — C1x Match room in light
- `Match-room-before.dc.html` — C1u Match room before kick-off
- `Lounge.dc.html` — C1l Conversation, The Lounge
- `Private-chat.dc.html` — C1p Conversation, private chat
- `Group-chat.dc.html` — C1g Conversation, group
- `Channel.dc.html` — C1c Conversation, channel
- `Help-chat.dc.html` — C1h Conversation, help chat
- `Empty-chat.dc.html` — C1e Conversation, empty
- `Sending-states.dc.html` — C1s Conversation, sending states
- `Media-states.dc.html` — C1m Conversation, picture and media states
- `Message-menu.dc.html` — C2 Message menu
- `Message-menu-mine.dc.html` — C2m Message menu, my own message
- `Reply-bar.dc.html` — C3 Reply bar
- `Composer.dc.html` — C4 Composer states
- `Voice-recorder.dc.html` — C5 Voice recorder
- `Voice-uploading.dc.html` — C5u Voice message uploading
- `Photo-picker.dc.html` — C6 Photo picker
- `Album-uploading.dc.html` — C6a Album uploading in the chat
- `Photo-editor.dc.html` — C7 Photo editor, draw and stickers
- `Photo-crop.dc.html` — C7c Photo editor, crop
- `Sticker-tray.dc.html` — C8 Sticker tray
- `Picture-viewer.dc.html` — C9 Picture viewer
- `Forward.dc.html` — C10 Forward to
- `Match-events.dc.html` — C11 Match header and events
- `Goal-moment.dc.html` — C11g Goal moment (new)
- `Match-stats.dc.html` — C12 Match stats
- `Match-lineups.dc.html` — C12l Match line-ups
- `Match-timeline.dc.html` — C12t Match timeline
- `Match-odds.dc.html` — C12o Match odds, finished
- `Join-gate.dc.html` — C13 Join gate in a group
- `All-gates.dc.html` — C13a Every gate that replaces the composer
- `Chat-waiting.dc.html` — C13w Private chat waiting for an answer
- `Members-only.dc.html` — C13m Group you can’t read yet
- `Message-info.dc.html` — C14 Message info (new)
- `Person-ask-first.dc.html` — D1 Person card, ask first
- `Person-team.dc.html` — D1t Person card, the team
- `Person-chatting.dc.html` — D1c Person card, chatting
- `Person-request-sent.dc.html` — D1s Person card, request sent
- `Person-wants-to-chat.dc.html` — D1r Person card, wants to chat
- `Person-blocked.dc.html` — D1b Person card, blocked
- `Person-all-relations.dc.html` — D1a Person card, the other relations
- `Send-request.dc.html` — D2 Send a chat request
- `Requests-received.dc.html` — D3 Requests, received (new)
- `Requests-sent.dc.html` — D3s Requests, sent (new)
- `Blocked-people.dc.html` — D3b Blocked people (new)
- `Group-info.dc.html` — E1 Group info
- `Join-questions.dc.html` — E2 Join a group, rules and questions
- `Create-room.dc.html` — E3 Create a group or channel
- `Room-settings.dc.html` — E4 Room settings
- `Room-members.dc.html` — E5 Members and requests
- `Invite-people.dc.html` — E6 Invite people
- `Invite-link.dc.html` — E7 Invite link
- `Join-by-link.dc.html` — E8 Join by link
- `Link-broken.dc.html` — E8x Invite link that doesn’t work
- `Delete-room.dc.html` — E9 Archive or delete a room
- `Account.dc.html` — F1 Account
- `Edit-profile.dc.html` — F2 Edit profile
- `Who-can-message.dc.html` — F3 Who can message me
- `Notification-settings.dc.html` — F4 Notifications
- `Theme.dc.html` — F5 Appearance, theme
- `Bubbles.dc.html` — F6 Appearance, bubbles
- `Wallpaper.dc.html` — F7 Appearance, wallpaper
- `Font.dc.html` — F8 Appearance, font
- `Language.dc.html` — F9 Language
- `Confirm-leave.dc.html` — G1 Confirm, leave group
- `Confirm-delete.dc.html` — G1d Confirm, delete message
- `Confirm-block.dc.html` — G1b Confirm, block
- `Toasts.dc.html` — G2 Toasts
- `Avatars.dc.html` — G3 Avatars
- `Skeletons.dc.html` — G4 Skeletons
- `Empty-states.dc.html` — G4e Empty states
- `Foundations.dc.html` — G5 Foundations
- `Team-inbox.dc.html` — H1 Team inbox
- `Moderation.dc.html` — H2 Moderation on a message
- `Help-thread-team.dc.html` — H2t Help chat, seen by the team
- `Follow-match.dc.html` — I1 Follow a match
- `Prediction-poll.dc.html` — I2 Prediction poll
- `Prediction-streak.dc.html` — I2s My predictions
- `Bet-slip.dc.html` — I3 Bet slip card in a chat
- `Lock-screen.dc.html` — I4 Live score on the lock screen
- `Saved-messages.dc.html` — I5 Saved messages
- `Folders.dc.html` — I6 Folders and pinned chats
- `Take-a-break.dc.html` — I7 Take a break
- `Break-on.dc.html` — I7o Chat list during a break
- `Mentions.dc.html` — I8 Mentions
- `Mention-picker.dc.html` — I8c Mention someone while typing
- `Pick-teams.dc.html` — J1 Choose your teams (new)
- `Catch-up.dc.html` — J2 While you were away (new)
- `Spoiler-shield.dc.html` — J3 Spoiler shield (new)
- `Report-message.dc.html` — J4 Report a message (new)
- `Report-sent.dc.html` — J4d Report sent (new)
- `Delete-account.dc.html` — J5 Delete account (new)
- `Permission-primer.dc.html` — J6 Before asking for permission (new)
- `Permission-denied.dc.html` — J6d Permission was refused (new)
- `Shared-media.dc.html` — J7 Shared photos and voice (new)
- `Search-in-chat.dc.html` — J8 Search in a chat (new)
- `Translated.dc.html` — J9 Messages translated in place (new)
- `Security.dc.html` — J10 Security (new)
- `Data-storage.dc.html` — J11 Data and storage (new)
- `Update-required.dc.html` — J12 Update needed (new)
- `Minute-jump.dc.html` — J13 Travel through the match (new)
- `Share-profile.dc.html` — J14 Share my profile (new)
- `Call-incoming.dc.html` — K1 Incoming video call (new)
- `Call-incoming-banner.dc.html` — K2 Incoming call while chatting (new)
- `Call-ringing.dc.html` — K3 Calling, before they answer (new)
- `Voice-ringing.dc.html` — K3v Voice call, ringing (new)
- `Voice-call.dc.html` — K4 Voice call (new)
- `Video-call.dc.html` — K5 Video call (new)
- `Call-options.dc.html` — K6 Call options (new)
- `Call-add-people.dc.html` — K6p Add people to the call (new)
- `Watch-along-call.dc.html` — K7 Watch-along call with the live score (new)
- `Group-call-grid.dc.html` — K7s Group call, six people (new)
- `Call-lobby.dc.html` — K8 Check yourself before joining (new)
- `Share-screen-start.dc.html` — K9 Share your screen (new)
- `Sharing-my-screen.dc.html` — K10 You’re sharing, inside the call (new)
- `Sharing-over-apps.dc.html` — K10o Sharing while you use the app (new)
- `Watching-shared-screen.dc.html` — K11 Watching someone’s screen (new)
- `Watching-landscape.dc.html` — K11l Watching full screen, phone turned (new)
- `Call-picture-in-picture.dc.html` — K12 Keep chatting during a call (new)
- `Call-weak-connection.dc.html` — K13 Weak connection (new)
- `Call-ended.dc.html` — K13e Call ended (new)
- `Call-no-answer.dc.html` — K13n No answer (new)
- `Calls.dc.html` — K14 Calls (new)
- `Calls-in-chat.dc.html` — K15 Calls in a conversation (new)
- `Who-can-call.dc.html` — K16 Who can call me (new)
- `Radio.dc.html` — L1 Radio (new)
- `Radio-player.dc.html` — L2 Radio player (new)
- `Match-commentary.dc.html` — L3 Match commentary (new)
- `Listen-together.dc.html` — L4 Listening together (new)
- `Radio-options.dc.html` — L5 Radio options (new)
- `Radio-guide.dc.html` — L6 Programme guide (new)
- `Radio-browse.dc.html` — L7 Find a station (new)
- `Radio-mini-player.dc.html` — L8 Radio playing while you chat (new)
- `Radio-in-a-chat.dc.html` — L8c Radio playing inside a chat (new)
- `Station-shared.dc.html` — L9 A station shared in a chat (new)
- `Radio-lock-screen.dc.html` — L10 Radio on the lock screen (new)
- `Radio-states.dc.html` — L11 Radio states (new)
- `Radio-replays.dc.html` — L12 Shows to hear again (new)
- `Watch.dc.html` — M1 Watch (new)
- `Live-stream.dc.html` — M2 Live stream with chat (new)
- `Live-stream-landscape.dc.html` — M3 Live stream, full screen (new)
- `Stream-options.dc.html` — M4 Stream options (new)
- `Stream-upcoming.dc.html` — M5 Before a stream starts (new)
- `Go-live-setup.dc.html` — M6 Set up a stream (new)
- `Going-live-host.dc.html` — M7 You’re live (new)
- `Stream-summary.dc.html` — M8 After your stream (new)
- `Stream-unavailable.dc.html` — M9 When a stream can’t play (new)
- `Stream-picture-in-picture.dc.html` — M10 Keep watching while you chat (new)
- `Stream-replay.dc.html` — M11 Watch again, with the big moments (new)
- `Stream-cast.dc.html` — M12 Play on another screen (new)
- `Stream-weak-connection.dc.html` — M13 Stream on a weak connection (new)
- `Motion-guide.dc.html` — N1 Motion guide (new)
- `Gestures.dc.html` — N2 Gestures and haptics (new)
