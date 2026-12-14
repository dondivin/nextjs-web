# OddsClub — mobile app (Flutter + Stacked)

The chat app for iOS and Android. Read first: `docs/MOBILE-APP-DESIGN.md` (design, foundations, build order),
`docs/CHAT-MOBILE-API.md` (the server), `docs/CHAT-MOBILE-SCREENS.md`.

## Run

```sh
cd apps/mobile
flutter pub get
flutter run                                   # the production API: https://api.avitburundi.com (the default)
```

Against the API on this computer (test data):

```sh
pnpm dev:api                          # from the repo root: http://localhost:3001 ; PUSH_TEST=on for the test push channel
pnpm seed:test                        # ana / ben / cleo @oddsclub.test, password oddsclub-test-1
flutter run --dart-define=OC_API_BASE=local                    # iOS simulator → localhost:3001, Android emulator → 10.0.2.2:3001
```

On a real phone against your Mac: `--dart-define=OC_API_BASE=http://192.168.x.x:3001`. Release builds need nothing:
`flutter build ipa` / `flutter build appbundle` use the production API.

## Layout (foundations first: features only import these)

| Folder | What |
|---|---|
| `lib/app/app.dart` | `@StackedApp`: every route, service, dialog and sheet. Generated next to it: `app.locator/router/dialogs/bottomsheets.dart` |
| `lib/services/` | API (`api/generated/` = client generated from the spec), session, config, live stream, theme, storage, logger |
| `lib/models/`, `lib/utils/`, `lib/constants/` | `OcError`; formatting, gradients, validators, SSE; env, limits, storage keys |
| `lib/ui/common/theme/` | palettes (generated from `design/mobile/tokens.json`), the 6 styles' surfaces, type, motion, shapes |
| `lib/ui/widgets/common/` | the shared widgets (`widgets.dart` exports them all) |
| `lib/ui/dialogs/`, `lib/ui/bottom_sheets/` | the confirm dialog and the options sheet |
| `lib/ui/views/` | screens: one folder each, `<name>_view.dart` + `<name>_viewmodel.dart`. Done: A1–A9 (start and account), `foundations` (developer gallery, home until the chat list exists) |
| `lib/ui/common/oc_form_model.dart` | base of every form view model: fields, errors under fields, server errors placed by their text, busy |
| `lib/services/start_service.dart` | where the app goes at start and after any sign-in (or when the server ends it) |
| `lib/services/chat_service.dart` | all chat data from the stream: rooms, messages, people, unread, previews; kept for offline |

## Generated files (committed; never edit by hand)

| Files | Regenerate with | Source |
|---|---|---|
| `lib/services/api/generated/*.g.dart` | `pnpm api:docs` (repo root) | the API description |
| `lib/ui/common/theme/oc_palettes.g.dart` | `dart run tool/gen_tokens.dart` | `design/mobile/tokens.json` |
| `lib/app/app.*.dart` | `dart run build_runner build --force-jit --delete-conflicting-outputs` | `lib/app/app.dart` |

Screen texts come from the server (`apps/api/src/i18n/strings.ts`, group `app.*` for app-only screens; the server adds
new keys to the database on start). A screen never writes its own words.

`--force-jit` is needed: some plugins use build hooks, which the default AOT build script can't compile.

## Check

```sh
flutter analyze && flutter test
```

Tests read real answers captured from a dev server with test accounts only (`test/fixtures/`). View models are tested
with the real services over a fake server (`test/helpers/oc_test_services.dart`).

End to end, on a simulator, against a **dev** API with `pnpm seed:test` (never production: it creates an account):

```sh
flutter test integration_test/account_flow_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/chat_list_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/conversation_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/people_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/groups_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/settings_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/team_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/match_stats_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001   # needs a match on the board with details (no football key on a dev server: put them on a test match by hand)
flutter test integration_test/break_shield_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
flutter test integration_test/edit_pin_delete_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001   # signs up a throwaway account and deletes it
flutter test integration_test/report_mention_test.dart -d <simulator id> --dart-define=OC_API_BASE=http://localhost:3001
```

Run the files one at a time (not the whole folder at once on one simulator).
