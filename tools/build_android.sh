#!/usr/bin/env bash
# Build a side-loadable community test APK on Linux. No upload or account needed.
set -euo pipefail
umask 077
dest="$(realpath -m "${1:-../BrickIslandCommunity.apk}")"
keys="$(realpath -m "${BRICK_ISLAND_KEYS:-${XDG_DATA_HOME:-$HOME/.local/share}/brick-island-community/debug}")"
cd "$(dirname "$0")/.."
project="$(pwd -P)"
if [[ "$keys" == "$project" || "$keys" == "$project/"* ]]; then
    echo "Set BRICK_ISLAND_KEYS to a directory outside the project." >&2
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

package=org.brickisland.commander.community
version_code="$(sed -n 's|^config/version_code=||p' project.godot)"
version_name="$(sed -n 's|^config/version="\(.*\)"$|\1|p' project.godot)"
if [[ ! "$version_code" =~ ^[1-9][0-9]*$ || ! "$version_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
   ! grep -Fxq "version/code=$version_code" export_presets.cfg ||
   ! grep -Fxq "version/name=\"$version_name\"" export_presets.cfg ||
   ! grep -Fxq "package/unique_name=\"$package\"" export_presets.cfg ||
   ! grep -Fxq 'permissions/internet=false' export_presets.cfg ||
   ! grep -Fxq 'package/signed=false' export_presets.cfg; then
    echo "Check the offline Android preset and matching version settings." >&2
    exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config"
mkdir -p "$XDG_CONFIG_HOME" "$(dirname "$dest")"
"$godot_bin" --headless --path . --import
"$godot_bin" --headless --path . --export-release Android "$tmp/unsigned.apk"

# Reuse only the community certificate. Never replace an incomplete key pair.
store="$keys/community.p12"
password="$keys/community.pass"
if [[ ! -e "$keys" ]]; then
    mkdir -p "$(dirname "$keys")"
    mkdir -m 700 "$keys"
    openssl rand -hex 32 > "$password"
    keytool -genkeypair -noprompt -storetype PKCS12 -keystore "$store" \
        -storepass:file "$password" -alias community -keyalg RSA -keysize 3072 \
        -validity 10000 -dname 'CN=Brick Island Community Test'
fi
if [[ ! -s "$store" || ! -s "$password" ]]; then
    echo "Incomplete test key pair. See tools/BUILD.md before changing BRICK_ISLAND_KEYS." >&2
    exit 1
fi
signer="$(keytool -exportcert -keystore "$store" -storepass:file "$password" \
          -alias community | sha256sum | cut -d' ' -f1)"
"$tools/zipalign" -P 16 4 "$tmp/unsigned.apk" "$tmp/aligned.apk"
"$tools/apksigner" sign --ks "$store" --ks-key-alias community --ks-pass "file:$password" \
    --v4-signing-enabled false --out "$tmp/signed.apk" "$tmp/aligned.apk"
"$tools/apksigner" verify --verbose --print-certs "$tmp/signed.apk" > "$tmp/signature.txt"
grep -Fx "Signer #1 certificate SHA-256 digest: $signer" "$tmp/signature.txt"
"$tools/zipalign" -c -P 16 4 "$tmp/signed.apk"
"$tools/aapt" dump badging "$tmp/signed.apk" > "$tmp/badging.txt"
grep -F "package: name='$package' versionCode='$version_code' versionName='$version_name'" "$tmp/badging.txt"
grep -Fx "native-code: 'arm64-v8a'" "$tmp/badging.txt"
grep -E '^(application-label:|sdkVersion|targetSdkVersion)' "$tmp/badging.txt"
if grep '^uses-permission' "$tmp/badging.txt"; then
    echo "Unexpected Android permission in the offline community APK." >&2
    exit 1
fi
cp "$tmp/signed.apk" "$dest"
sha256sum "$dest"
