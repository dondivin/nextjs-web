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

Made on 2026-12-30 from the app as it is now.

| File | Size | Where |
|---|---|---|
| `icon_512.png` | 512 × 512 | Play Console: App icon |
| `feature_graphic_1024x500.png` | 1024 × 500 | Play Console: Feature graphic |
| `screenshots/phone_1…7` | 1080 × 1920 | Play Console: Phone screenshots (2 to 8) |
| `../apple/iphone/1…7` | 1320 × 2868 | App Store Connect: iPhone 6.9" |
| `../apple/ipad/1…7` | 2064 × 2752 | App Store Connect: iPad 13" (the app also runs on iPad) |

The screens are the app's own, with made-up people and messages. After a design change, from `apps/mobile`:

```sh
mkdir -p /tmp/talkbie-renders
OUT=/tmp/talkbie-renders flutter test test/tool/render_store_test.dart
python3 store/make_screenshots.py /tmp/talkbie-renders play
python3 store/make_screenshots.py /tmp/talkbie-renders iphone
python3 store/make_screenshots.py /tmp/talkbie-renders ipad
python3 store/play/make_feature_graphic.py store/play/feature_graphic_1024x500.png
```

Needs Pillow (`pip3 install pillow`). The people and messages are in `test/tool/render_store_test.dart`, the headlines and colours in
`../make_screenshots.py`. Tests have no emoji font, so the pictures have no emoji. `test/unit/store_texts_test.dart` checks the sizes and the words.
