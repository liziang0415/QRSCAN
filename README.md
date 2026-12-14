# QRSCAN

A native macOS menu-bar QR scanner, under development.

## Milestone 1 prototype

- Menu-bar actions for Scan Screen, Camera Scan, Settings, and Quit.
- Configurable global shortcut, default **Control + Shift + Q**, with conflict feedback and saved preferences.
- Screen-recording permission guidance and camera permission status.
- On-demand screen capture and QR detection diagnostic that reports counts.
- SwiftUI settings, a shared Xcode scheme, automated tests, and GitHub Actions CI.

**This is not yet a complete QR scanner.** Browser opening is milestone 2, visual selection is milestone 3, and camera scanning is milestone 4. Camera Scan currently explains that limitation without activating a camera. See [PLAN.md](PLAN.md).

## Build and run

Requires macOS 14 or later and full Xcode 16.4 or newer. Open `QRSCAN.xcodeproj`, select the **QRSCAN** scheme and **My Mac**, then Run. No third-party runtime dependencies or Apple developer account are needed for local unsigned builds.

From a terminal, if Xcode is installed at `/Applications/Xcode.app`:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Debug -derivedDataPath build CODE_SIGNING_ALLOWED=NO
open build/Build/Products/Debug/QRSCAN.app
```

Find the QR viewfinder icon in the menu bar. Settings appears on first launch; opening the app again also brings Settings forward. Choose the shortcut letter by its US physical key position and include Control or Command. Apply saves it only after successful registration; a conflicting replacement keeps the previous shortcut.

Choose **Scan Screen** or press the shortcut. Grant Screen Recording access to QRSCAN in System Settings when you want to test real screen capture. If macOS requests a relaunch, quit and reopen the same build, then retry. Permissions can be tied to the app's location/signing identity; moving or rebuilding unsigned apps may require permission recovery. QRSCAN does not request Accessibility or Input Monitoring access.

The diagnostic captures connected displays once, decodes locally, and shows the number of decoded QR codes. It does not open links, retain history, write screenshots, or log decoded content. If any display fails, it reports failure rather than a misleading successful total.

## Tests

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project QRSCAN.xcodeproj -scheme QRSCAN -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Release -derivedDataPath build ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO
```

Tests generate synthetic QR images in memory and cover URL/Unicode decoding, blank images, separate occurrences of the same payload, shortcut validation/persistence, and real Carbon shortcut conflict/replacement behavior. The shortcut integration tests temporarily reserve Control+Option+Shift+Command+J/K and release them at test completion. They require a logged-in macOS GUI session.

Both architectures compile; running tests on Apple Silicon does not verify Intel runtime behavior. Hardware, screen permissions, and minimum-OS verification are tracked in [docs/M1-validation.md](docs/M1-validation.md).

## Project maintenance

The generated Xcode project and shared scheme are committed. You only need [XcodeGen](https://github.com/yonaskolb/XcodeGen) if changing `project.yml`:

```sh
brew install xcodegen
xcodegen generate
```

CI uses macOS 15 with Xcode 16.4, runs tests, and compiles both architectures. Public release signing/notarization is deferred. No license has been selected yet; public source visibility alone does not grant an open-source license.
