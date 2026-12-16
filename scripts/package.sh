#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' QRSCAN/Info.plist)
if [[ "${1:-v$version}" != "v$version" ]]; then
    echo "Expected tag v$version" >&2
    exit 1
fi

mode=${2:-unnotarized}
case "$mode" in
    unnotarized) signing=(--sign - --timestamp=none) ;;
    notarized)
        : "${SIGN_IDENTITY:?Developer ID Application identity required}" "${NOTARY_PROFILE:?Keychain profile required}"
        [[ "$SIGN_IDENTITY" == "Developer ID Application: "* ]] || exit 1
        signing=(--sign "$SIGN_IDENTITY" --timestamp) ;;
    *) echo "Invalid packaging mode" >&2; exit 1 ;;
esac

python3 -m venv build/dmg-env
build/dmg-env/bin/python -m pip install -q -r packaging/requirements.txt
out="$PWD/build/release"
mkdir -p "$out"
stage=$(mktemp -d "$out/staging.XXXXXX")
trap 'rm -rf "$stage"' EXIT
archive="$out/QRSCAN-$version.xcarchive"
xcodebuild archive -quiet -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Release \
    -destination 'generic/platform=macOS' -archivePath "$archive" -derivedDataPath build/archive \
    ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO
app="$stage/QRSCAN.app"
ditto "$archive/Products/Applications/QRSCAN.app" "$app"
codesign --force --options runtime --entitlements scripts/camera.entitlements "${signing[@]}" "$app"
dmg="QRSCAN-$version-universal-$mode.dmg"
build/dmg-env/bin/dmgbuild -s packaging/settings.py -D "app=$app" QRSCAN "$stage/$dmg"
if [[ "$mode" == notarized ]]; then
    codesign "${signing[@]}" "$stage/$dmg"
    xcrun notarytool submit "$stage/$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$stage/$dmg"
fi
(cd "$stage" && shasum -a 256 "$dmg" > "$dmg.sha256")
scripts/verify-release.sh "$stage/$dmg" "$version" "$mode"
mv "$stage/$dmg" "$stage/$dmg.sha256" "$out/"
echo "$out/$dmg"
