# QRSCAN

Scan QR codes from your displays or built-in camera in the macOS menu bar. **One HTTP or HTTPS link opens automatically** in your default browser. Use trusted codes.

## Install the v0.1.1 preview

[Download the unnotarized prerelease](https://github.com/liziang0415/QRSCAN/releases/tag/v0.1.1) for macOS 14 or later. The DMG contains Apple silicon and Intel code. Intel execution and physical camera checks are still pending.

**Gatekeeper may block this ad hoc signed build.** It has no Developer ID signature or Apple notarization. If blocked, [build locally](#build-and-run) or wait for a notarized build.

1. Download the universal DMG and its matching .sha256 file to Downloads. Run the following in Terminal and check for OK.

   ```sh
   cd ~/Downloads
   shasum -a 256 -c QRSCAN-0.1.1-universal-unnotarized.dmg.sha256
   ```

2. Quit any other QRSCAN copy, open the DMG, drag QRSCAN onto Applications and eject the disk image. Open QRSCAN from Applications. Look for the QR viewfinder in the menu bar.
3. Choose **Scan Screen** or **Camera Scan**. Grant only the requested permission in System Settings → Privacy & Security. Relaunch if prompted. Debug and release builds have separate permissions and preferences.

![QRSCAN disk image in Finder](docs/installer.png)

If macOS cannot verify the developer, follow [Apple’s instructions](https://support.apple.com/en-us/102445). Only if you trust this download, use **System Settings → Privacy & Security → Open Anyway** for QRSCAN. Stop if macOS reports damage or malware.

## Features

- Menu-bar actions for Scan Screen, Cancel Scan, Camera Scan, Settings, and Quit.
- Configurable global shortcut, default **Control + Shift + Q**, with conflict feedback and saved preferences.
- Screen-recording permission guidance and camera permission status.
- Capture all displays once, then open a single valid HTTP/HTTPS QR link in the default browser.
- Copyable text results, no-code feedback, multiple-code detection, cancellation, and retryable failures.
- SwiftUI settings, a shared Xcode scheme, automated tests, and GitHub Actions CI.

## First launch and Settings (0.3.0 development build)

The v0.1.1 download above still uses the original Settings form. [Build this branch](#build-and-run) for the redesigned controls. Build with Xcode 26 or newer to see native Liquid Glass on macOS 26 and later. Earlier systems use standard bordered controls.

On a new installation, choose **Scan Screen** or **Camera Scan** to request only the access you need. **Set Up Later** dismisses the introduction. Existing installations skip it. Open the QR viewfinder in the menu bar and choose **Settings** at any time.

![QRSCAN welcome screen](docs/settings/welcome.png)

### General

Click the shortcut or press **Command-R** in General. Hold Control or Command, optionally add Shift or Option, and press a letter. QRSCAN uses the physical US key position. A successful registration saves immediately. Escape cancels. If a replacement conflicts, the previous shortcut stays active. **Reset to Default** restores Control-Shift-Q.

![General settings](docs/settings/general.png)

### Permissions and About

Under **Permissions**, check Screen Recording and Camera separately. If denied, open System Settings from the affected row. Return to QRSCAN and select **Try Again** when available. Relaunch if macOS asks. Granting access alone never starts a new scan.

![Permission controls in dark mode](docs/settings/permissions.png)

See [M7 verification](docs/M7-validation.md) for the Settings checklist.

### Update notifications

The public v0.1.1 release has no update checker. Install the first update-aware DMG manually when it becomes available, or build this branch. In the 0.3.0 development build, choose **Check for Updates…** in the menu bar or **Settings → About**. Daily checks are opt-in. The preview build includes preview releases by default. Switch that off to follow stable releases only.

![About and update preferences](docs/settings/updates.png)

A dot beside the menu-bar icon indicates an available update. Review the signed notes and choose **View Release**, **Remind Me Later** or **Skip This Version**. Manual checks include skipped versions. Checks contact GitHub and never upload scans. QRSCAN does not automatically download, install or relaunch. Check the DMG checksum, quit the old copy, replace it in Applications, eject the DMG and reopen the app.

See [update verification and release instructions](docs/M8-validation.md).

## Shortcuts and startup

Hold the screen shortcut for one scan. Release it before scanning again. In a result window, press **Shift-Command-C** to copy the whole payload or **Command-R** to scan again. Escape cancels a picker or closes a result.

In **Settings → General** (Startup in v0.1.1), turn on **Launch QRSCAN at login** if desired. Approve it in Login Items if macOS asks. For a stable login item, use an installed app at a fixed path.

Sleep and session switching cancel scans and pause the camera. After wake, start a new scan explicitly. Switching Spaces or changing displays cancels an active screen capture or picker. See [measurements and remaining checks](docs/M5-validation.md).

## Camera Scan

Choose **Camera Scan** from the menu bar and allow camera access when prompted. Hold a printed QR or a phone displaying a code in front of the built-in MacBook camera. No microphone or screen recording permission is needed for this mode.

A single web link opens automatically. Other content is available to copy. Multiple codes freeze the preview so you can click a number or use Tab, Shift-Tab and Return. Escape cancels. The camera stops after detection. Choose **Scan Again** to restart it.

Closing or minimizing the window stops capture. Starting a screen scan pauses live camera scanning. Finish or cancel an active choice first. If access is denied, use **Review Permissions** and then **Open System Settings** (Open Camera Settings in v0.1.1), grant access and try again. Relaunch if macOS asks.

![Camera picker rendered with a synthetic frame](docs/M4-camera.png)

[Camera validation](docs/M4-validation.md) covers the automated checks and remaining hardware tests. See [PLAN.md](PLAN.md) for the next milestone.

## Build and run

Requires macOS 14 or later and full Xcode 16.4 or newer. Open `QRSCAN.xcodeproj`, select the **QRSCAN** scheme and **My Mac**, then Run. No third-party runtime dependencies or Apple developer account are needed for local unsigned builds.

From a terminal, if Xcode is installed at `/Applications/Xcode.app`:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Debug -derivedDataPath build CODE_SIGNING_ALLOWED=NO
open build/Build/Products/Debug/QRSCAN.app
```

## Screen Scan

Find the QR viewfinder icon in the menu bar. Opening the app again brings Settings forward after onboarding.

Choose **Scan Screen** or press the shortcut. Grant Screen Recording access to QRSCAN in System Settings when you want to test real screen capture. If macOS requests a relaunch, quit and reopen the same build, then retry. Permissions can be tied to the app's location/signing identity; moving or rebuilding unsigned apps may require permission recovery. QRSCAN does not request Accessibility or Input Monitoring access.

A single valid HTTP/HTTPS URL opens once in your default browser. Text, Wi-Fi payloads, other schemes, malformed URLs, and URLs containing credentials appear as copyable text. When several codes appear, click a numbered outline on the frozen screen. Use **Tab** or **Shift-Tab** to move between codes, **Return** to choose, and **Escape** to cancel. Hovering over a target updates the preview. No-code feedback closes automatically after three seconds.

Use **Cancel Scan** in the menu to discard an in-flight scan. Scans time out after 20 seconds. A failed display invalidates the entire scan, so partial results cannot launch a link. Closing a result releases its content and any retained images. QRSCAN does not retain history, write screenshots, or log decoded content. QRSCAN's own windows are excluded from capture.

## Try the picker

Run `swift scripts/make-fixtures.swift` from the project directory and open `/tmp/codex-qrscan-fixtures/qrscan-multiple.png` in Preview. Choose **Scan Screen**. The two example.com links have different paths. Check the preview before selecting one.

![Numbered QR targets with the first link selected](docs/M3-picker.png)

See [picker verification](docs/M3-validation.md) for coverage and remaining hardware checks.

## Tests

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project QRSCAN.xcodeproj -scheme QRSCAN -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Release -derivedDataPath build ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO
```

Tests generate synthetic QR images in memory and cover URL/Unicode decoding, blank images, separate occurrences of the same payload, shortcut validation/persistence, and real Carbon shortcut conflict/replacement behavior. The shortcut integration tests temporarily reserve Control+Option+Shift+Command+J/K and release them at test completion. They require a logged-in macOS GUI session.

Routing/coordinator tests cover malformed URLs, cancellation, stale completions, duplicate triggers, timeouts, browser failures, and retaining multiple-display results. Live screen tests and remaining hardware limitations are recorded in [docs/M2-validation.md](docs/M2-validation.md). Running tests on Apple Silicon does not verify Intel runtime behavior. Minimum-OS checks remain tracked in [docs/M1-validation.md](docs/M1-validation.md).

## Project maintenance

The generated Xcode project and shared scheme are committed. You only need [XcodeGen](https://github.com/yonaskolb/XcodeGen) if changing `project.yml`:

```sh
brew install xcodegen
xcodegen generate
```

CI runs tests and verifies universal DMGs on macOS 15 with Xcode 16.4 and macOS 26 with the current runner toolchain. See [packaging and validation](docs/M6-validation.md). This public repository has no license.
