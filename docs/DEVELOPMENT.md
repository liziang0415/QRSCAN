# Build and test QRSCAN

For everyday use, [install the DMG](INSTALL.md). These instructions are for developers who want to inspect or run the published scanner.

## Choose a version

| Source | What you get |
| --- | --- |
| [v0.1.1](https://github.com/liziang0415/QRSCAN/tree/v0.1.1) | Source matching the public DMG, including the screen picker and camera |
| [main](https://github.com/liziang0415/QRSCAN/tree/main) | Original diagnostic prototype with the updated user documentation. It counts detected codes. |
| [Settings PR](https://github.com/liziang0415/QRSCAN/pull/14) and [update checks PR](https://github.com/liziang0415/QRSCAN/pull/16) | Development work on onboarding, newer Settings and optional update notices |

## Run the release source

Use macOS 14 or later and full Xcode 16.4 or newer. Quit other QRSCAN copies first so the global shortcut is available. You can run a local Debug build without a paid developer account.

From a folder where you want a new checkout, run

```sh
git clone --branch v0.1.1 --depth 1 https://github.com/liziang0415/QRSCAN.git QRSCAN-0.1.1
cd QRSCAN-0.1.1
open QRSCAN.xcodeproj
```

Select the **QRSCAN** scheme and **My Mac**, then choose **Product → Run**. Look for the menu-bar icon. The Debug build has its own preferences and permissions.

Alternatively, from the checkout with Xcode installed at its usual location, run

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Debug -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
open build/Build/Products/Debug/QRSCAN.app
```

## Run tests

Use a logged-in Mac session. The shortcut tests briefly reserve Control + Option + Shift + Command with J and K. The second command checks compilation for both processor families. Running on Apple silicon does not establish Intel runtime support.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project QRSCAN.xcodeproj -scheme QRSCAN -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
xcodebuild build -project QRSCAN.xcodeproj -scheme QRSCAN -configuration Release -derivedDataPath build ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO
```

For a quick functional check, try the [text QR code](first-scan.png). To test multiple codes from the v0.1.1 checkout, run

```sh
swift scripts/make-fixtures.swift
open /tmp/codex-qrscan-fixtures/qrscan-multiple.png
```

Choose **Scan Screen** and check the two example.com destinations. Press Escape to cancel.

## Project maintenance

The Xcode project and shared scheme are committed. Only install [XcodeGen](https://github.com/yonaskolb/XcodeGen) when changing `project.yml`. Run `xcodegen generate` from the checkout and commit the regenerated project alongside the configuration.

See [Contributing](../CONTRIBUTING.md), the [release build procedure](https://github.com/liziang0415/QRSCAN/blob/v0.1.1/docs/M6-validation.md) and [open hardware checks](https://github.com/liziang0415/QRSCAN/issues/10). This repository has no license.
