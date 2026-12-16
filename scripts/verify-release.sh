#!/bin/bash
set -euo pipefail
zip=${1:?Specify a release ZIP}
version=${2:?Specify the expected version}
mode=${3:?Specify unnotarized or notarized}
[[ "$(basename "$zip")" == "QRSCAN-$version-universal-$mode.zip" ]]
(cd "$(dirname "$zip")" && shasum -a 256 "$(basename "$zip")" | cmp - "$(basename "$zip").sha256")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ditto -x -k "$zip" "$tmp"
app="$tmp/QRSCAN.app"
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == io.github.liziang0415.QRSCAN ]]
[[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "$version" ]]
[[ "$(plutil -extract LSMinimumSystemVersion raw "$plist")" == 14.0 ]]
[[ -z "$(find "$app" -name '*.xctest' -print)" ]]
architectures=$(lipo -archs "$app/Contents/MacOS/QRSCAN")
for arch in arm64 x86_64; do
    [[ " $architectures " == *" $arch "* ]]
done
codesign --verify --deep --strict --all-architectures --verbose "$app"
codesign -d --xml --entitlements - "$app" > "$tmp/entitlements.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.device.camera' "$tmp/entitlements.plist")" == true ]]
case "$mode" in
    unnotarized) codesign -dv "$app" 2>&1 | grep -Fx 'Signature=adhoc' ;;
    notarized)
        xcrun stapler validate "$app"
        spctl --assess --type execute --verbose "$app" ;;
    *) exit 1 ;;
esac
