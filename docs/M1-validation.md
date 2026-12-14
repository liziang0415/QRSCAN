# Milestone 1 validation

## Implementation choices

- Deployment target: macOS 14.0; Swift 5 language mode with complete strict-concurrency checking.
- Native SwiftUI settings hosted in AppKit windows; `LSUIElement` keeps the utility in the menu bar.
- Carbon `RegisterEventHotKey` handles shortcuts through the application event target, without an event tap or broad keyboard permissions. Registration is transactional: reserve a replacement before unregistering the prior key. Settings requires Control or Command, avoiding unmodified text-entry shortcuts and the Option-only behavior change reported on early macOS 15. [Apple discussion](https://developer.apple.com/forums/thread/763878)
- `SCScreenshotManager.captureImage(contentFilter:configuration:)` provides the capture diagnostic. Its availability was checked against the installed SDK headers: macOS 14.0. Newer rectangle/screenshot overloads are not used. [Apple reference](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager)
- Vision `VNDetectBarcodesRequest`, restricted to QR codes, runs within a capture actor rather than on the main UI actor. [Apple reference](https://developer.apple.com/documentation/vision/vndetectbarcodesrequest)
- CI explicitly selects Xcode 16.4 on macOS 15. [Runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md)

## Local evidence (2026-12-14)

- Xcode 27.2 (27B52), Apple Silicon host.
- Debug build and all 7 XCTest cases passed.
- [GitHub Actions run 49297255177](https://github.com/liziang0415/QRSCAN/actions/runs/49297255177) passed unit tests and both architecture builds on Xcode 16.4 for implementation commit `42ef49f`.
- Release universal build succeeded; `lipo -archs` reports `x86_64 arm64`.
- Settings inspected through accessibility and screenshot tools: default shortcut registered, native controls visible, screen recording not allowed, camera not requested.
- Clicking Scan Screen without permission displayed the expected permission/relaunch guidance.
- Initial UI automation timed out for the menu-only app; reopening Settings allowed inspection.
- Automated key presses from Finder did not produce an observable scan transition. Global shortcut delivery requires a physical-key check; registration and conflict tests alone do not prove delivery.
- No screen-recording permission was granted by automation. Real capture is not yet verified.

## Manual acceptance checklist

Run on macOS 14 and a current macOS version. Record the OS, hardware, commit, and result.

- [ ] Launch, close Settings, and verify the menu-bar icon remains available.
- [ ] Focus another app and physically press Control+Shift+Q; verify QRSCAN responds.
- [ ] Apply a different shortcut, relaunch, and verify persistence and delivery.
- [ ] Try a known registered conflict; verify feedback and preservation of the old shortcut.
- [ ] Deny screen access; retry and confirm useful guidance with no crash.
- [ ] Grant screen access, relaunch if required, and scan a visible synthetic QR code.
- [ ] Test a blank screen, several codes, and multiple connected displays.
- [ ] Verify no camera prompt at launch and no camera indicator from the milestone-1 Camera Scan placeholder.
- [ ] Check light/dark appearance, keyboard navigation, and VoiceOver labels.

Milestone 1 has implemented code and local build/test evidence. Do not mark the full acceptance gate complete until minimum-OS, physical-shortcut, real-capture, checks have passed. Hosted CI has passed.
