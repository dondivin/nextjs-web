# Google Play pictures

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
