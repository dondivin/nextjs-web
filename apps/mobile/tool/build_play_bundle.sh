#!/usr/bin/env bash
# Builds the App Bundle for Google Play (docs/PLAY-RELEASE.md, "Building a release").
#
#   tool/build_play_bundle.sh                              the production API (https://api.avitburundi.com)
#   tool/build_play_bundle.sh https://api.other.example    another API (a test server)
#
# Refuses what would make an upload useless or dangerous: a plain-http or local server address
# (the app would call the emulator address 10.0.2.2 or "local"), or no upload key. After the build
# it checks the bundle is signed with the upload key, and prints the version Play will see (each
# upload needs a higher build number: the "+N" in pubspec.yaml).
set -euo pipefail

api_url="${1:-https://api.avitburundi.com}"
fail() { echo "error: $*" >&2; exit 1; }

case "$api_url" in
  https://*) ;;
  *) fail "the API address must start with https:// (got \"$api_url\")." ;;
esac
case "$api_url" in
  *example.com*|*localhost*|*10.0.2.2*|*127.0.0.1*) fail "\"$api_url\" is not a real server address." ;;
esac

cd "$(dirname "$0")/.."
# The upload key: TALKBIE_ANDROID_KEY_PROPERTIES if set, else where tool/create_upload_key.sh writes it,
# else an ignored android/key.properties. Exported so Gradle signs with the same file.
props="${TALKBIE_ANDROID_KEY_PROPERTIES:-}"
if [ -z "$props" ]; then
  for candidate in "$HOME/.talkbie/android-upload/key.properties" android/key.properties; do
    if [ -f "$candidate" ]; then props="$candidate"; break; fi
  done
fi
[ -n "$props" ] && [ -f "$props" ] \
  || fail "no upload key: set TALKBIE_ANDROID_KEY_PROPERTIES (tool/create_upload_key.sh writes it)."
TALKBIE_ANDROID_KEY_PROPERTIES="$props"; export TALKBIE_ANDROID_KEY_PROPERTIES
echo "Upload key: $props"
command -v keytool >/dev/null || fail "keytool not found (add Android Studio's JDK bin folder to PATH)."

# Without the Firebase file the app builds and runs, but no call rings and no message shows when it is closed.
firebase="android/app/google-services.json"
if [ "${TALKBIE_WITHOUT_PUSH:-}" != "1" ]; then
  [ -f "$firebase" ] || fail "$firebase is missing: calls would not ring when the app is closed (docs/NOTIFICATIONS.md). To build without it: TALKBIE_WITHOUT_PUSH=1 $0"
  grep -q '"com.talkbie.app"' "$firebase" || fail "$firebase is not for com.talkbie.app."
fi

version="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"
echo "Building TalkBie $version ($api_url)"
flutter build appbundle --release --dart-define=OC_API_BASE="$api_url"

bundle="build/app/outputs/bundle/release/app-release.aab"
[ -f "$bundle" ] || fail "the build did not produce $bundle."

# The bundle's certificate must be the upload key's, or Play refuses the upload.
read_prop() { grep -E "^$1=" "$props" | head -1 | cut -d= -f2-; }
TALKBIE_KEYTOOL_PASS="$(read_prop storePassword)" ; export TALKBIE_KEYTOOL_PASS
expected="$(keytool -list -v -keystore "$(read_prop storeFile)" -storepass:env TALKBIE_KEYTOOL_PASS \
  -alias "$(read_prop keyAlias)" | awk '/SHA256:/{print $2; exit}')"
unset TALKBIE_KEYTOOL_PASS
actual="$(keytool -printcert -jarfile "$bundle" | awk '/SHA256:/{print $2; exit}')"
[ -n "$expected" ] && [ "$expected" = "$actual" ] \
  || fail "the bundle is signed with $actual, not the upload key ($expected)."

echo
echo "Ready to upload: $bundle"
echo "  version $version, signed with the upload key ($actual)"
