#!/bin/bash
set -euo pipefail
dmg=${1:?Specify a release DMG}
version=${2:?Specify the expected version}
mode=${3:?Specify unnotarized or notarized}
[[ "$(basename "$dmg")" == "QRSCAN-$version-universal-$mode.dmg" ]]
(cd "$(dirname "$dmg")" && shasum -a 256 "$(basename "$dmg")" | cmp - "$(basename "$dmg").sha256")
hdiutil verify "$dmg"
work=$(mktemp -d)
tmp="$work/mount"
mkdir "$tmp"
cleanup() {
    hdiutil detach "$tmp" || return 1
    rm -f "$work/entitlements.plist"
    rmdir "$tmp" "$work"
}
if ! hdiutil attach -readonly -nobrowse -mountpoint "$tmp" "$dmg"; then
    rm -f "$work/entitlements.plist"
    rmdir "$tmp" "$work"
    exit 1
fi
trap cleanup EXIT
[[ "$(readlink "$tmp/Applications")" == /Applications ]]
[[ -s "$tmp/.DS_Store" ]]
[[ -n "$(find "$tmp" -maxdepth 1 -name '.background*' -print)" ]]
app="$tmp/QRSCAN.app"
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIconFile raw "$plist")" == QRSCAN.icns ]]
[[ -s "$app/Contents/Resources/QRSCAN.icns" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == io.github.liziang0415.QRSCAN ]]
[[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "$version" ]]
[[ "$(plutil -extract LSMinimumSystemVersion raw "$plist")" == 14.0 ]]
[[ -z "$(find "$app" -name '*.xctest' -print)" ]]
architectures=$(lipo -archs "$app/Contents/MacOS/QRSCAN")
for arch in arm64 x86_64; do
    [[ " $architectures " == *" $arch "* ]]
done
codesign --verify --deep --strict --all-architectures --verbose "$app"
codesign -d --xml --entitlements - "$app" > "$work/entitlements.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.device.camera' "$work/entitlements.plist")" == true ]]
case "$mode" in
    unnotarized) codesign -dv "$app" 2>&1 | grep -Fx 'Signature=adhoc' ;;
    notarized)
        codesign --verify --strict "$dmg"
        xcrun stapler validate "$dmg"
        spctl --assess --type open --context context:primary-signature --verbose "$dmg"
        spctl --assess --type execute --verbose "$app" ;;
    *) exit 1 ;;
esac
# For update announcements, use the app inside the verified image, even after archive cleanup.
if [[ -n "${4:-}" ]]; then
    cp "$plist" "$4"
fi
