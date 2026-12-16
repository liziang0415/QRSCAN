# M8 update checks

## Current scope

QRSCAN 0.3.0 build 4 implements the notification fallback. The app reads release metadata and can open a GitHub release page at the user's request. It cannot download an installer, replace itself, launch a helper, or restart a scan. Manual DMG installation remains available.

Two local probe apps (builds 4 and 5, distinct test bundle ID) embedded Sparkle 2.11.0 with the same hardened runtime, camera entitlement and ad hoc signature as QRSCAN. Both passed deep signature checks. On Apple silicon macOS 27.2.1, the loader rejected the embedded framework in both probes because the team identities did not match. The probes failed before installation could start. QRSCAN ships without Sparkle. See [Sparkle's library validation guidance](https://sparkle-project.org/documentation/).

Keep interactive installation disabled until a signed, writable Applications copy can complete an upgrade. Test a read-only DMG, interrupted download, invalid signature, helper identity, exactly one relaunch, shortcut and login persistence, permissions, camera activity and pending results before enabling installation. Track these in [issue #15](https://github.com/liziang0415/QRSCAN/issues/15).

## How checks work

- Automatic checks default to off. Manual checks run on request. Enabling checks schedules one immediately if none ran in the last day. The last attempt persists across launches. Turning checks off cancels an outstanding background request.
- Checks use an ephemeral HTTPS session with a fixed user agent and the public [GitHub releases endpoint](https://docs.github.com/en/rest/releases/releases). No authentication, clipboard data, scan contents, device identifiers or analytics are sent. GitHub receives normal network metadata such as an IP address. The response is limited to the newest 100 releases and 4 MB.
- The checker requires a numeric three-part version and a higher integer build. It verifies an Ed25519 signature on release metadata including the SHA-256 digest of the final DMG, name, channel, minimum OS, version, build and plain-text summary. It checks the signed digest against GitHub's uploaded asset record. No release-provided URL or HTML is rendered. The browser link uses the fixed repository and validated tag.
- The app does not verify a file downloaded by a browser. Use the published checksum before installing. The update key does not supply an Apple Developer ID or notarization.
- Daily notices change the menu item and add a dot to the menu-bar icon. They never bring a window forward. A skipped build stays hidden on scheduled checks. Manual checks show it again. Remind Me Later dismisses the notice until another check.

## Preparing an announcement

1. On a trusted Mac, use the existing Ed25519 key in the login Keychain under QRSCAN release signing (Ed25519). The app contains only its public key. Before distribution, confirm a recoverable encrypted backup under owner control. Never put private key material in Git, logs, release assets or CI artifacts. No separate backup was created during development.
2. Increment both version and build in Info.plist. Set QRUpdateChannel to preview or stable to match GitHub's prerelease flag. Use the release process in [M6 validation](M6-validation.md). Publish the tested DMG and checksum. Keep both local files in build/release.
3. Write a short plain-text description (up to 2000 UTF-8 bytes). Run the following from the project root after the release is public, using the matching version, mode and notes file.

```sh
scripts/prepare-update.sh 0.3.0 unnotarized path/to/summary.txt > build/announcement.txt
```

4. The script downloads the public DMG and checksum, compares both against the tested files, mounts and verifies the image and checks the public release metadata. It reads the version and key from the mounted app and signs the metadata with the local Keychain key. Stop on any failure. The script does not publish.
5. Append the single generated comment on its own line at the end of the GitHub release description. Preserve the human-readable notes. Confirm the announcement from an older test build. Newer releases without a valid matching announcement fail verification. Never replace a published asset in place.
6. Only for a new trust chain, `swift scripts/sign-update.swift create` creates a fresh local key and prints its public half. It refuses to overwrite an existing key. Changing the embedded key requires a separately trusted manual migration for existing clients.

## Verification

On macOS 27.2.1, 50 XCTest cases passed. Tests include simulated offline failures, an interrupted response, invalid signatures and digest substitution, incompatible versions, draft and preview filtering, skip and reminder behavior, scheduling, disabled checks, cancellation and an active simulated camera. The GitHub endpoint returned no newer releases on both channels. A transient timeout on a repeated probe cleared on retry.

The universal DMG passed mounted verification. A fixture using the local DMG digest and real signing tool was accepted by the checker configured as an older build. A mismatched digest was rejected. The complete post-publication workflow and an upgrade between published builds remain untested. Local checks did not change the installed app.

![Manual update check in dark mode](settings/updates-dark.png)
