#!/usr/bin/env bash
# One Android preset and app identity. Only the local signing key differs.
set -euo pipefail
umask 077
release=false
if [[ "${1:-}" == --release ]]; then
    release=true
    shift
fi
if (( $# > 1 )) || [[ "${1:-}" == -* ]]; then
    echo "Usage: $0 [--release] [output.apk]" >&2
    exit 2
fi
dest="$(realpath -m "${1:-../BrickIsland.apk}")"
cd "$(dirname "$0")/.."
project="$(pwd -P)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
if "$release"; then
    keys="$(realpath -m "${BRICK_SIGNING_DIR:-$data/brick-commander/signing}")"
    store="$keys/release.p12"
    password="$keys/password"
    signer="$(cat tools/android_cert.sha256)"
else
    keys="$(realpath -m "${BRICK_ISLAND_KEYS:-$data/brick-island/test-signing}")"
    store="$keys/test.p12"
    password="$keys/test.pass"
fi
if [[ "$keys" == "$project" || "$keys" == "$project/"* || "$dest" == "$project/"* ||
      "$dest" == "$keys/"* || "$dest" != *.apk ]]; then
    echo "Use an external key directory and a separate .apk output outside the source tree." >&2
    exit 1
fi

godot_bin="${GODOT:-godot}"
export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
export JAVA_HOME="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
export PATH="$JAVA_HOME/bin:$PATH"
tools="$ANDROID_HOME/build-tools/${BUILD_TOOLS_VERSION:-36.0.0}"
for tool in "$tools"/{zipalign,aapt,apksigner} "$ANDROID_HOME/platform-tools/adb" "$JAVA_HOME/bin/keytool"; do
    [[ -x "$tool" ]] || { echo "Missing build tool: $tool" >&2; exit 1; }
done

package=org.brickisland.commander
version_code="$(sed -n 's|^config/version_code=||p' project.godot)"
version_name="$(sed -n 's|^config/version="\(.*\)"$|\1|p' project.godot)"
if [[ ! "$version_code" =~ ^[1-9][0-9]*$ || ! "$version_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
   ! grep -Fxq "version/code=$version_code" export_presets.cfg ||
   ! grep -Fxq "version/name=\"$version_name\"" export_presets.cfg ||
   ! grep -Fxq "package/unique_name=\"$package\"" export_presets.cfg ||
   ! grep -Fxq 'permissions/internet=true' export_presets.cfg ||
   ! grep -Fxq 'user_data_backup/allow=false' export_presets.cfg ||
   ! grep -Fxq 'package/signed=false' export_presets.cfg; then
    echo "Check the Android preset and matching version settings." >&2
    exit 1
fi

# A release build must never create or fall back to a development key.
if ! "$release" && [[ ! -e "$keys" ]]; then
    mkdir -p "$(dirname "$keys")"
    mkdir -m 700 "$keys"
    openssl rand -hex 32 > "$password"
    keytool -genkeypair -noprompt -storetype PKCS12 -keystore "$store" \
        -storepass:file "$password" -alias test -keyalg RSA -keysize 3072 \
        -validity 10000 -dname 'CN=Brick Island Local Test'
fi
if [[ ! -s "$store" || ! -s "$password" ]]; then
    echo "Missing or incomplete signing files. See tools/BUILD.md." >&2
    exit 1
fi
if ! "$release"; then
    signer="$(keytool -exportcert -keystore "$store" -storepass:file "$password" \
              -alias test | sha256sum | cut -d' ' -f1)"
    echo "Local test signature. Use a separate test device. Keep the installed game and its saves." >&2
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config"
mkdir -p "$XDG_CONFIG_HOME" "$(dirname "$dest")"
"$godot_bin" --headless --path . --import
"$godot_bin" --headless --path . --export-release Android "$tmp/unsigned.apk"

"$tools/zipalign" -P 16 4 "$tmp/unsigned.apk" "$tmp/aligned.apk"
"$tools/apksigner" sign --ks "$store" --ks-pass "file:$password" \
    --v4-signing-enabled false --out "$tmp/signed.apk" "$tmp/aligned.apk"
"$tools/apksigner" verify --verbose --print-certs "$tmp/signed.apk" > "$tmp/signature.txt"
if [[ "$(grep -E '^Signer #[0-9]+ certificate SHA-256 digest:' "$tmp/signature.txt")" != "Signer #1 certificate SHA-256 digest: $signer" ]]; then
    echo "Unexpected signing certificate. Refusing an incompatible APK." >&2
    exit 1
fi
"$tools/zipalign" -c -P 16 4 "$tmp/signed.apk"
"$tools/aapt" dump badging "$tmp/signed.apk" > "$tmp/badging.txt"
grep -F "package: name='$package' versionCode='$version_code' versionName='$version_name'" "$tmp/badging.txt"
grep -Fx "native-code: 'arm64-v8a'" "$tmp/badging.txt"
grep -E '^(application-label:|sdkVersion|targetSdkVersion)' "$tmp/badging.txt"
if [[ "$(grep '^uses-permission' "$tmp/badging.txt")" != "uses-permission: name='android.permission.INTERNET'" ]]; then
    echo "Only android.permission.INTERNET for update checks is expected." >&2
    exit 1
fi
if [[ -e "$dest" ]]; then
    "$tools/apksigner" verify --print-certs "$dest" > "$tmp/previous.txt"
    grep -Fxq "Signer #1 certificate SHA-256 digest: $signer" "$tmp/previous.txt" || {
        echo "Refusing to replace an APK signed by another key." >&2
        exit 1
    }
fi
cp "$tmp/signed.apk" "$dest"
sha256sum "$dest"
