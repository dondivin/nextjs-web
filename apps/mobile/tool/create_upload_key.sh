#!/usr/bin/env bash
# Creates the Android upload key for Google Play (docs/PLAY-RELEASE.md, "Signing").
#
#   tool/create_upload_key.sh [directory]      default: ~/.talkbie/android-upload
#
# Writes <directory>/upload-keystore.jks and <directory>/key.properties (owner-only permissions),
# then prints the certificate fingerprints. The directory must be outside this repository, and an
# existing key is never overwritten: losing or replacing it means asking Google to reset it.
#
# The password is asked twice without echo, or taken from TALKBIE_UPLOAD_KEY_PASSWORD (for a
# non-interactive run). It is handed to keytool through the environment, never as an argument,
# so it does not show in the process list.
set -euo pipefail

dir="${1:-$HOME/.talkbie/android-upload}"
alias_name="upload"
dname="${TALKBIE_UPLOAD_KEY_DNAME:-CN=TalkBie upload key, O=TalkBie}"

fail() { echo "error: $*" >&2; exit 1; }

command -v keytool >/dev/null || fail "keytool not found (it comes with Android Studio's JDK: add its bin folder to PATH)."

created=""
[ -d "$dir" ] || { mkdir -p "$dir"; created=1; }
dir="$(cd "$dir" && pwd -P)"
repo="$(cd "$(dirname "$0")" && git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -n "$repo" ]; then
  repo="$(cd "$repo" && pwd -P)"
  case "$dir/" in "$repo"/*)
    [ -n "$created" ] && rmdir "$dir"
    fail "$dir is inside the repository; keep the key outside it." ;;
  esac
fi

keystore="$dir/upload-keystore.jks"
props="$dir/key.properties"
[ -e "$keystore" ] && fail "$keystore already exists; it is never overwritten."
[ -e "$props" ] && fail "$props already exists; it is never overwritten."

password="${TALKBIE_UPLOAD_KEY_PASSWORD:-}"
if [ -z "$password" ]; then
  read -r -s -p "Password for the upload key (at least 12 characters): " password; echo
  read -r -s -p "Same password again: " again; echo
  [ "$password" = "$again" ] || fail "the passwords differ."
fi
[ "${#password}" -ge 12 ] || fail "the password needs at least 12 characters."
case "$password" in *$'\n'*|*\\*) fail "the password cannot contain a backslash or a new line." ;; esac

umask 077
export TALKBIE_KEYTOOL_PASS="$password"
keytool -genkeypair -noprompt \
  -keystore "$keystore" -storetype PKCS12 \
  -storepass:env TALKBIE_KEYTOOL_PASS -keypass:env TALKBIE_KEYTOOL_PASS \
  -alias "$alias_name" -keyalg RSA -keysize 4096 -validity 10000 \
  -dname "$dname" >/dev/null

# PKCS12 uses one password for the store and the key.
cat > "$props" <<PROPS
storeFile=$keystore
storePassword=$password
keyAlias=$alias_name
keyPassword=$password
PROPS
chmod 600 "$keystore" "$props"

echo "Upload key created:"
echo "  $keystore"
echo "  $props"
echo
keytool -list -v -keystore "$keystore" -storepass:env TALKBIE_KEYTOOL_PASS -alias "$alias_name" \
  | grep -E '^\s*(SHA1|SHA256):'
unset TALKBIE_KEYTOOL_PASS
echo
echo "Next:"
echo "  1. Back up BOTH files and the password in your password manager now."
echo "  2. export TALKBIE_ANDROID_KEY_PROPERTIES=\"$props\""
echo "  3. tool/build_play_bundle.sh   (see docs/PLAY-RELEASE.md)"
