# Google Play texts and pictures

The answers to the store's forms are in `docs/STORE-FORMS.md`.

## Texts (English and French, between `<en-US>` and `<fr-FR>`)

| File | Limit | Play Console field |
|---|---|---|
| `short_description.txt` | 80 characters | Short description |
| `full_description.txt` | 4,000 | Full description |
| `whats_new.txt` | 500 | Release notes |

`test/unit/store_texts_test.dart` checks the limits. The line about Google Translate needs `GOOGLE_TRANSLATE_KEY` on the
server: take it out if there is no key. The App Store's texts are in `../apple/app_store.txt`.

## Pictures

**Make these again before sending them** (2026-12-30): they show matches, which are switched off, the old welcome text and an old
"Partner" tag.

| File | Size | Play Console field |
|---|---|---|
| `icon_512.png` | 512 × 512 | App icon |
| `feature_graphic_1024x500.png` | 1024 × 500 | Feature graphic |
| `screenshots/phone_1_welcome.png` … `phone_4_matches.png` | 1080 × 1920 | Phone screenshots (2 to 8) |

The screenshots are the app's real screens (real fonts and icons) with made-up people, messages and matches. To redo them
after a design change, from `apps/mobile`:

```sh
mkdir -p /tmp/talkbie-renders
OUT=/tmp/talkbie-renders flutter test test/tool/render_store_test.dart       # draws welcome, chats, conversation, matches
python3 store/play/make_screenshots.py /tmp/talkbie-renders store/play/screenshots
python3 store/play/make_feature_graphic.py store/play/feature_graphic_1024x500.png
```

Needs Pillow (`pip3 install pillow`). The fake people and texts are in `test/tool/render_store_test.dart`; the headlines
and colours are in `make_screenshots.py`. The colour emoji font is not available in tests, so the pictures use no emoji.
