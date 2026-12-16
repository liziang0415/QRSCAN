# v0.1.1 packaging and validation

The release target uses `io.github.liziang0415.QRSCAN`. Debug retains `local.qrscan.app`. Quit other copies before testing to avoid a shortcut conflict. No license is included.

## Reproduce the preview

Use a Mac with full Xcode and Python 3.11 or newer. Packaging installs pinned dependencies into build/dmg-env. The installed app requires no Python runtime. From the repository root run the README tests and then run

```sh
scripts/package.sh v0.1.1
scripts/verify-release.sh build/release/QRSCAN-0.1.1-universal-unnotarized.dmg 0.1.1 unnotarized
```

The archive in build/release is an intermediate build. Distribute only the verified DMG and matching SHA-256 file. Each packaging run can produce a different digest. Tag pushes generate a separate CI artifact with notes for review. Publishing to GitHub Releases is manual. Use the same tested commit for the tag and the package.

On macOS 27.2.1 (Apple silicon), 38 tests passed. The locally extracted preview launched from a temporary Applications directory. Both Mach-O slices, version, minimum OS, signature and camera entitlement were checked. Gatekeeper assessment rejected the ad hoc build. A local launch does not exercise Finder quarantine.

## Refresh the artwork

The icon and background are committed. To regenerate from the repository root, run

```sh
mkdir -p build/QRSCAN.iconset
swift packaging/artwork.swift
iconutil -c icns build/QRSCAN.iconset -o QRSCAN/QRSCAN.icns
```

Open the DMG in Finder and check the icon positions against the [installer screenshot](installer.png). The Finder layout is defined in packaging/settings.py.

## Follow-up verification

Record the tag, commit, downloaded checksum, macOS version, hardware and results in [issue #10](https://github.com/liziang0415/QRSCAN/issues/10). Avoid sharing personal payloads or screen captures.

- Download through a browser on a fresh Mac, check the hash and follow the README. Record any Gatekeeper block. Repeat on Intel and macOS 14.
- Grant screen access, relaunch and test one trusted link, multiple targets, cancellation and text. Check mixed-scale displays.
- Allow Camera, scan printed and phone-displayed codes and check that closing the window releases the camera. Test denial and recovery.
- Quit, reopen and check shortcut persistence and optional login launch.

## Developer ID release when credentials become available

Use a new version for signed distribution. On a trusted Mac with a Developer ID Application certificate and a stored notarytool keychain profile, export SIGN_IDENTITY and NOTARY_PROFILE and run `scripts/package.sh "v$VERSION" notarized` with VERSION matching Info.plist.

The signing step enables hardened runtime and camera access. The script signs the app and then the DMG, submits the DMG, staples the ticket to the DMG and generates a checksum. It validates the ticket and checks Gatekeeper assessments for the image and the mounted app. See [Apple’s notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

For GitHub Actions, first merge the workflow to the default branch. Protect the developer-id environment with version-tag restrictions and required reviewers. Set environment secrets DEVELOPER_ID_P12_BASE64, P12_PASSWORD, SIGN_IDENTITY, APPLE_ID, TEAM_ID and APP_PASSWORD (app-specific). Dispatch Package release on a reviewed version tag with notarize enabled. The separate job uses an ephemeral hosted Mac. Ordinary PRs and tag pushes need no signing credentials. This path remains untested pending credentials.
