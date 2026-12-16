#!/bin/bash
# Prepare an announcement only after a public download matches the locally tested DMG.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
version=${1:?Supply the released version, for example 0.3.0}
mode=${2:?Supply unnotarized or notarized}
notes=${3:?Supply a short plain-text summary file}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$mode" == unnotarized || "$mode" == notarized ]]
name="QRSCAN-$version-universal-$mode.dmg"
repo=liziang0415/QRSCAN
url="https://github.com/$repo/releases/download/v$version"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for asset in "$name" "$name.sha256"; do
    curl -fsSL --proto '=https' --proto-redir '=https' "$url/$asset" -o "$work/$asset"
    cmp "build/release/$asset" "$work/$asset"
done
scripts/verify-release.sh "$work/$name" "$version" "$mode" "$work/AppInfo.plist" >&2
curl -fsS "https://api.github.com/repos/$repo/releases/tags/v$version" > "$work/release.json"
metadata=$(python3 - "$work/release.json" "$name" "v$version" <<'PY'
import json, sys
with open(sys.argv[1]) as source:
    release = json.load(source)
if release['draft'] or release['tag_name'] != sys.argv[3]:
    sys.exit('Expected a published release for this tag')
asset, = [a for a in release['assets'] if a['name'] == sys.argv[2] and a['state'] == 'uploaded']
print('preview' if release['prerelease'] else 'stable', asset['digest'])
PY
)
read -r channel digest <<< "$metadata"
swift scripts/sign-update.swift "$channel" "$work/AppInfo.plist" "$work/$name" "$notes" "$digest"
