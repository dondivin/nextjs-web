# Google Play: signing and building a release (TalkBie mobile app)

How the Android app gets from this repository to the Play Store. Application ID: **`com.talkbie.app`**. It can
never change once a build is uploaded to Play. The version is the `version:` line of `apps/mobile/pubspec.yaml`
(`1.0.0+1`): the `+N` is the build number Play sees, and every upload needs a higher one.

## 1. Signing

The release build reads the **upload key** from **outside the repository** (`apps/mobile/android/app/build.gradle.kts`):

1. Create it once, on your own machine (it asks you for a password, 12 characters or more):
   ```sh
   cd apps/mobile
   tool/create_upload_key.sh        # writes ~/.talkbie/android-upload/{upload-keystore.jks,key.properties}
   ```
   It refuses a folder inside the repository and never overwrites an existing key. It prints the SHA-1 and
   SHA-256 fingerprints (Firebase and Google sign-in ask for them).
2. **Back up both files and the password in your password manager straight away.** Never commit them: `.gitignore`
   already refuses `key.properties`, `*.jks` and `*.keystore`.
3. Point the build at it (add this line to `~/.zshrc` to keep it):
   ```sh
   export TALKBIE_ANDROID_KEY_PROPERTIES=~/.talkbie/android-upload/key.properties
   ```
   (or copy `key.properties` to `apps/mobile/android/key.properties`, which is ignored).

Google Play keeps the real app signing key (Play App Signing, accepted at the first upload). The upload key only
proves an upload comes from you; if you lose it, Google can reset it. A lost app signing key cannot be reset.

Without the key, `flutter build apk --release` still works (an APK to hand to a tester, signed with the **debug**
key, which Play refuses). **Building a Play bundle stops with an error**, so a debug-signed bundle can never be
uploaded by mistake.

## 2. Building

```sh
cd apps/mobile
tool/build_play_bundle.sh                              # production API: https://api.avitburundi.com
tool/build_play_bundle.sh https://api.other-server.com # another API (a test server)
```

It needs `android/app/google-services.json` (docs/NOTIFICATIONS.md): without it calls don't ring when the app is closed, so the script refuses.
`TALKBIE_WITHOUT_PUSH=1` in front builds anyway.

The script refuses a plain-http or local server address and a missing key, then checks that the bundle is signed
with the upload key. Output: `apps/mobile/build/app/outputs/bundle/release/app-release.aab`. Raise the `+N` in
`pubspec.yaml` before each upload.

For an APK to install directly (one file per phone type; `arm64-v8a` fits almost every recent phone):
```sh
flutter build apk --release --split-per-abi
```

## 3. Before the first upload

- Play Console: create the app (name TalkBie, default language, free), then the store listing, the privacy policy
  address, the data safety form and the content rating. **Every answer is in `docs/STORE-FORMS.md`** (the App Store too),
  with how reviewers sign in (§2).
- A Play Console account created after November 2023 needs a **closed test with at least 12 testers opted in for 14
  days in a row** before it can ask for production access. Check Google's current rules before you start counting.
- Read the pre-launch report (Play's automatic test on real devices) and fix crashes before production.
