# QRSCAN — macOS QR scanner development plan

The [v0.1.1 DMG](https://github.com/liziang0415/QRSCAN/releases/tag/v0.1.1) is available for testing. [M7 Settings](docs/M7-validation.md) is implemented for 0.2.0 with manual acceptance checks open. [Hardware checks](https://github.com/liziang0415/QRSCAN/issues/8) and [distribution checks](https://github.com/liziang0415/QRSCAN/issues/10) remain open.
[M8 automatic checks](docs/M8-validation.md) are implemented for the 0.3.0 preview. Installation remains manual.

Updated: 2026-12-16
Source: initial product planning discussion.

## 1. Goal and confirmed requirements

Build a small Mac app that makes scanning a QR code as quick as taking a screenshot.

- Press a global keyboard shortcut to capture the screen and scan for QR codes.
- When exactly one QR code contains a web URL, open it in the default browser.
- When multiple QR codes are present, let the user select one in a visual UI.
- Provide a camera mode with a live MacBook camera preview and QR scanning.
- Manage development through GitHub, including issues, pull requests, CI, and releases.

This document tracks the work. GitHub repository: https://github.com/liziang0415/QRSCAN (public). The [v0.1.1 DMG prerelease](https://github.com/liziang0415/QRSCAN/releases/tag/v0.1.1) is for testing only.

## 2. Proposed defaults

These carry forward the earlier proposal and can be changed during implementation.

| Decision | Proposed default |
| --- | --- |
| App name | QRSCAN |
| App type | Native menu-bar utility, with settings and a camera window |
| Platform | macOS 14+, Apple Silicon and Intel; verify API availability and build coverage in the first milestone |
| Implementation | Swift, SwiftUI, and AppKit |
| Screen scope | Capture all connected displays once per shortcut invocation |
| Shortcut | Configurable, defaults to Control + Shift + Q |
| Camera results | Pause after a result; use Scan Again to resume |
| Data handling | Decode locally, retain images only in memory, no scan history or telemetry |
| Distribution | GitHub Releases first |

## 3. User flows

### Screen scan

1. User presses the shortcut or chooses Scan Screen from the menu bar.
2. Check screen-capture permission. If unavailable, show clear permission guidance and a retry path.
3. Capture each display before presenting any overlay, then detect QR codes off the main thread.
4. Wait for all requested displays to finish before deciding whether there is exactly one result.
5. Route the result:

| Result | Behavior |
| --- | --- |
| No decoded QR codes | Show a brief, non-blocking “No QR code found” message |
| One HTTP or HTTPS URL with a valid host | Open once in the default browser |
| One non-web payload | Show readable content with Copy and Close actions |
| Multiple decoded QR codes | Show frozen-screen overlays with selectable outlines and numbered labels |
| Capture or detection failure | Show a useful error and retry action; never treat failure as “no codes” |

If one display fails to capture, report the partial failure rather than automatically opening the only result from another display. This avoids claiming that only one code exists when some screens were not scanned.

For multiple results, clicking an outline or selecting with Tab/Shift-Tab and Enter routes only that code. Escape cancels. Close all overlays before opening a browser or showing a result panel. Display a compact payload/domain preview for the focused code, with accessible labels and visible keyboard focus.

Count separate visible QR occurrences separately, even if they contain identical text. Suppress duplicate detector observations of the same physical code without collapsing distinct locations.

### Camera scan

1. User chooses Camera Scan from the menu bar.
2. Request camera access only when needed and show a live preview from the built-in camera.
3. Analyze frames in the background with at most one detection request in flight; drop stale frames.
4. Once a frame contains decoded codes, freeze that frame and pause scanning.
5. Route one result using the same rules as screen mode; show selectable outlines for multiple results.
6. Keep Scan Again available to resume. Never open another tab merely because a code stays in view.
7. Closing the window stops capture and releases the camera. Handle unavailable, busy, disconnected, or denied camera access with actionable UI.

The selectable outlines must refer to the frozen analyzed frame, not a later live frame. Account for preview mirroring and aspect-fill cropping when placing them.

### Menu and settings

- The menu contains Scan Screen, Cancel Scan, Camera Scan, Settings and Quit.
- Settings groups the shortcut and login preference under General, access recovery under Permissions and build details under About.
- While a scan or picker is active, ignore repeated shortcut triggers. Pause camera detection before beginning a screen scan so modes cannot race to open results.

## 4. Technical design

| Component | Responsibility |
| --- | --- |
| App shell | Menu-bar lifecycle, settings, and window ownership |
| Shortcut service | Global shortcut registration, changes, and conflict feedback |
| Permission service | Screen/camera permission state and recovery guidance |
| Screen capture service | One image per display, with display identity, pixel dimensions, and screen geometry |
| Camera service | Session lifecycle, preview, frame delivery, and interruption handling |
| QR detector | Shared image-to-QR decoding; payloads and normalized bounds |
| Scan coordinator | Active scan identity, cancellation, state transitions, and result aggregation |
| Selection UI | Screen overlays and camera selection, mouse and keyboard interaction |
| Result router | URL classification, one-time browser opening, and non-web result presentation |

Use ScreenCaptureKit's `SCScreenshotManager` for single-frame capture; check the chosen method against the macOS deployment target rather than assuming every current overload is available. [Apple reference](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager)

Use Vision's `VNDetectBarcodesRequest`, restricted to QR symbology, for shared decoding. It returns barcode observations; retain decodable payloads and their positions. [Apple reference](https://developer.apple.com/documentation/vision/vndetectbarcodesrequest)

Plan AVFoundation for camera capture, SwiftUI for settings/result views, and AppKit for overlays and application integration. Confirm the shortcut registration mechanism during the first milestone; prefer a narrow solution that does not require broad keyboard monitoring permissions.

### Data and state

- `ScanSession`: unique ID, source, phase, cancellation state, and an action-consumed flag.
- `CapturedFrame`: source/display ID, image, dimensions, orientation, and geometry metadata.
- `DetectedQRCode`: occurrence ID, frame ID, raw payload, normalized bounds, and payload classification.
- Screen phases: idle → permission check → capture → detection → selection/result → idle.
- Camera phases: stopped → permission check → scanning → paused selection/result → scanning or stopped.
- Reject stale callbacks after cancellation, window closure, or a new session.
- Consume the result action atomically so double clicks and concurrent callbacks cannot open duplicate tabs.

### Coordinate correctness

Keep Vision normalized coordinates, captured-image pixels, macOS screen points, and preview coordinates distinct. Centralize conversions and test them. Cover Retina scaling, negative display origins, portrait displays, mixed display sizes, image orientation, camera mirroring, and preview cropping. Cancel a frozen-screen selection if its display configuration becomes invalid.

### Content handling

Automatically open only validated HTTP/HTTPS URLs with a host. Show other schemes, plain text, Wi-Fi payloads, and malformed URLs in the copyable result panel. Do not execute commands, join networks, or launch custom URL schemes automatically. Preserve the original text for copying.

Do not save screenshots, camera frames, or decoded payloads to logs. Release captured images after selection or dismissal. No backend is needed for the planned features.

## 5. GitHub development process

### Repository setup

- Choose owner, repository visibility, final app/bundle name, and license before publishing.
- Commit the Xcode project with a shared scheme, app sources, tests, and synthetic QR fixtures.
- Add README, CONTRIBUTING, issue templates, a concise PR template, and this plan.
- Document local prerequisites, build/test commands, and permission setup.
- Keep signing material and local user settings out of version control.

Suggested layout:

```text
QRSCAN.xcodeproj/
QRSCAN/
  App/
  Capture/
  Detection/
  Coordination/
  UI/
  Services/
QRSCANTests/
  Fixtures/
docs/
.github/
  workflows/
PLAN.md
README.md
```

### Issues and pull requests

Create one GitHub milestone per milestone below, with focused issues for its deliverables. Each issue records expected behavior, acceptance criteria, and dependencies. Use short feature branches and focused PRs into `main`. PRs describe the behavior change and automated/manual verification; include screenshots or a short recording when UI changes.

Configure required build/test checks where repository settings support them. Keep `main` buildable. Do not require release credentials for ordinary PR checks.

### CI and releases

- On PRs and pushes to `main`: build and run meaningful unit tests on a compatible macOS runner with an explicit Xcode selection.
- Validate supported architecture builds; distinguish cross-compilation from tests actually executed on hardware.
- Use synthetic fixtures so CI does not need screen or camera permissions.
- On a version tag such as `v0.1.0`: produce an app archive and downloadable ZIP or DMG, checksums, and release notes.
- Use a separate release job for Developer ID signing, notarization, and stapling when credentials are available. Confirm packaging and notarization order for the selected artifact format during release implementation.
- Test installation of the downloaded artifact on a Mac. Label any unsigned development artifact clearly; do not present it as a finished public installer.
- Record manual hardware checks with the release commit and tested macOS versions.

## 6. Milestones and acceptance criteria

### M1 — App shell and technical validation

- [x] Create the repository/project structure and shared Xcode scheme.
- [x] Add menu-bar entry points and settings.
- [x] Register a configurable global shortcut with failure feedback.
- [ ] Validate capture, decoding, and permission behavior on the minimum target.
- [x] Add PR build/test workflow.

**Implementation evidence:** see [M1 validation](docs/M1-validation.md). Capture/permission validation on macOS 14 and physical global-shortcut delivery remain open.

**Done when:** the app builds locally and in CI, stays available from the menu bar, and receives its shortcut while another app is active. API availability and shortcut implementation are documented.

### M2 — Single-result screen scanning

- [x] Capture all displays once per invocation and decode off the main thread.
- [x] Handle zero/one result, URL opening, copyable text, and capture errors.
- [x] Add scan cancellation and duplicate-action prevention.
- [x] Add fixture tests for decoding and result routing.

**Validation:** [M2 evidence and remaining hardware checks](docs/M2-validation.md).

**Done when:** one visible URL QR opens exactly once in the default browser; text is copyable; no-code and permission failures have clear outcomes. Multiple results remain available for the M3 picker and never trigger arbitrary opening.

### M3 — Multiple-code selection

- [x] Add frozen overlays, numbered outlines, focused previews, and selection.
- [x] Implement Tab/Shift-Tab, Enter, Escape, and accessibility labels.
- [x] Test point mapping for negative origins, portrait displays, and 1× / 2× scaling.
- [ ] Verify alignment on physical mixed-scale monitors.
- [x] Handle display changes and guarantee overlay cleanup.

See [picker verification](docs/M3-validation.md).

**Done when:** selecting any visible code on supported display configurations opens or shows only that result; cancellation leaves no overlay or pending browser action.

### M4 — Camera mode

- [x] Add permission flow, built-in camera preview, and bounded frame processing.
- [x] Reuse decoding and result routing.
- [x] Freeze successful frames, select multiple codes, and add Scan Again.
- [x] Stop sessions on close and recover from camera interruptions.

- [ ] Verify printed and phone-displayed codes and camera release on MacBook hardware.

See [camera verification](docs/M4-validation.md) and [issue #6](https://github.com/liziang0415/QRSCAN/issues/6).

**Done when:** printed and phone-displayed codes scan, a stationary code cannot repeatedly open tabs, and closing the window releases the camera.

### M5 — Reliability and polish

- [x] Test permission denial, revocation, and recovery with controlled permission states.
- [x] Test shortcut conflicts, repeated presses, screen/camera mode switching, and stale callbacks.
- [x] Exercise simulated sleep, wake, Space changes, display changes, and camera interruptions.
- [x] Improve keyboard commands, accessibility feedback, and error messages.
- [x] Measure detector latency, idle usage, and synthetic camera processing. Tune detection frequency.
- [x] Add optional launch at login and test approval and failure states.
- [ ] Verify real device permissions, camera resource use, VoiceOver, full-screen Spaces, physical displays, sleep/wake, and login startup on hardware.

See [M5 measurements and manual checks](docs/M5-validation.md).

**Done when:** the manual test matrix passes without stuck overlays, duplicate tabs, UI hangs, or leaked camera sessions. Document measured performance and remaining platform limitations.

### M6 — v0.1.0 release

- [x] Finish README, usage screenshots, setup instructions, and known limitations.
- [ ] Validate architecture support and installation from the release artifact.
- [ ] Complete signing/notarization for the public distribution path when credentials are supplied.
- [x] Publish a versioned GitHub Release with artifacts and release notes (unnotarized prerelease).

See [M6 verification](docs/M6-validation.md) and [issue #10](https://github.com/liziang0415/QRSCAN/issues/10) for remaining installation and hardware tests.

**Done when:** another user can download the intended release artifact, install it, grant permissions, and complete both screen and camera flows using the documentation.

## 7. Verification matrix

| Area | Automated checks | Manual checks |
| --- | --- | --- |
| QR decoding | Zero, one, multiple, duplicate payloads at different locations, rotated and low-quality fixtures | Small codes and real content on screens/printed material |
| Routing | HTTP/HTTPS, missing host, malformed input, Unicode, text, Wi-Fi, custom schemes | Default-browser behavior and clipboard result |
| State | Repeated triggers, cancellation, late callbacks, action consumed once | Rapid keyboard/mouse actions and mode switching |
| Geometry | Bounds transformations, scale, negative origins, mirroring/cropping | Retina/external displays, portrait orientation, camera overlays |
| Permissions | Mocked permission/error paths | Fresh install, denial, grant, revocation, recovery |
| Lifecycle | Coordinator transitions and session cleanup contracts | Sleep/wake, camera busy/disconnected, window close, app quit |
| Distribution | Build/package checks | Downloaded-artifact install and first launch on supported systems |

## 8. Roadmap after v0.1.1

Prioritize the two tasks every user encounters first. Make QRSCAN easy to set up, then make it easy to keep up to date. Version targets and defaults below are proposals. Continue the open hardware checks alongside development.

| Order | Target | What users gain |
| --- | --- | --- |
| M7 | 0.2.0 | A simpler first launch, shortcut recorder and clearer permission help |
| M8 | 0.3.0 | Automatic update checks and a choice of when to install |
| M9 | 0.4.0 | A choice of how to handle links and a way to scan an image without capturing the screen |
| M10 | 1.0 candidate | A verified install and upgrade path across supported Macs |

### M7 — Simpler Settings and first run

The 0.2.0 development build replaces the 560 × 690 form with three compact pages. See [M7 verification](docs/M7-validation.md) for screenshots, coverage and open manual checks.

- [x] **First launch.** Offer **Scan Screen** with the current shortcut and **Camera Scan** with a short explanation of each. Include **Set up later** and show where to find the menu-bar icon. Request access only for the chosen action. Existing users skip this introduction.
- [x] **General.** Show the active shortcut as a single control, e.g. **⌃⇧Q**. Click or focus it to record a replacement. Preserve supported key combinations, Escape to cancel, Reset to Default and inline conflict feedback. Keep the previous binding active if registration fails. Put Launch at Login below it.
- [x] **Permissions.** Give Screen Recording and Camera one row each with a plain-language purpose, text status and one relevant action. Show **Open System Settings** after denial, refresh on return and offer **Try Again** when available. Explain when macOS requires a relaunch. Never start a scan just because access changed.
- [x] **About.** Show version, build, preview status, release notes and a short privacy explanation. Reserve this space for M8. Keep unavailable controls hidden.
- [x] Keep Scan Screen, Camera Scan and Cancel Scan in the menu bar. Move transient scanning feedback out of the preferences form. Preserve an accessible cancellation path and route permission errors directly to the affected row.
- [x] Use native Liquid Glass controls on macOS 26 and later, with a standard fallback, system colors and a window that fits smaller displays. Update DESIGN.md and the README screenshots when implemented.

**Acceptance test.** On a clean launch, start either mode without seeing a prompt for the other. Change a shortcut using only the keyboard, try a conflicting shortcut and relaunch. Verify the last working binding and login preference survive. Test granted, denied and revoked access, VoiceOver, light and dark appearance, and a 1280 × 800 display. No action may be clipped.

### M8 — Automatic updates

**Implementation status** (see [M8 validation](docs/M8-validation.md) and [issue #15](https://github.com/liziang0415/QRSCAN/issues/15))

- [x] Test two hardened ad hoc Sparkle builds. Both failed library validation before an upgrade could begin.
- [x] Implement the notification fallback with daily opt-in checks, menu and About controls, preview filtering, reminders and skipping.
- [x] Verify signed release metadata and the GitHub asset digest. Prepare announcements from a verified public DMG.
- [ ] Confirm encrypted signing key backup and validate a published announcement from an older build.
- [ ] Qualify interactive upgrades, scan-safe relaunch and interrupted installation recovery before offering automatic installation.

Keep the GitHub DMG and the current no-fee distribution path. Evaluate [Sparkle 2](https://sparkle-project.org/documentation/) with a signed update archive and a small HTTPS update feed listing eligible releases. The update signature verifies the download for QRSCAN. [Apple Developer ID and notarization](https://developer.apple.com/developer-id/) remain separate work for Gatekeeper.

1. **Prove the upgrade first.** Build two internal versions with increasing `CFBundleVersion` values. Test upgrading a copy in Applications, including helper signatures, permissions, shortcut persistence and login-item registration. Start with the current ad hoc signing setup. If that path fails, ship notifications with a link to the verified release page while keeping in-app installation disabled.
2. **Add controls.** Put **Check for Updates…** in the menu bar and About. Offer opt-in daily background checks, with the last successful check and a way to turn them off. Show version, release notes, **Install and Relaunch**, **Remind Me Later** and **Skip This Version**. Keep checks quiet when current or offline. Manual checks always explain the outcome.
3. **Publish safely.** Embed the public verification key and keep the private key in a protected signing environment with a secure backup. Sign the final DMG after any stapling. Update the feed only after the public asset downloads and validates. Separate stable and preview releases. Preview users may follow previews, while stable users must explicitly opt in. Never offer an older build or an incompatible macOS version.
4. **Protect active work.** Defer relaunch during capture, selection or an open result. Offer unattended installation only as a separate, default-off preference after the interactive upgrade passes. Require a writable installed copy and guide users running from a mounted DMG to Applications. Keep scan data, clipboard contents and device identifiers out of update requests.

**Migration.** v0.1.1 has no updater. Users must install the first updater-enabled DMG manually once. Explain this in the README and release notes. Keep manual DMGs available if the update service is unavailable.

**Acceptance test.** Upgrade from one published test build to the next and verify exactly one installed app launches. Test a bad signature, interrupted download, unavailable feed, skipped version, preview filtering, a read-only volume and an active camera session. A failed update must leave the working version usable. With checks disabled, verify no background update requests occur.

### M9 — More control over scans

Ship these independently so either can be released sooner.

- [ ] **Link handling.** Add a General preference for **Open in browser**, **Ask first** or **Copy link**. Preserve the existing automatic behavior on upgrade. In Ask first, show the hostname and selectable full URL before opening. Apply the same rules to screen, camera and selected results. Continue treating malformed links, credentials and unsupported schemes as text.
- [ ] **Scan Image…** Let users choose a local PNG or JPEG, or explicitly choose **Scan Clipboard Image**. Reuse the detector and result picker. Never monitor the clipboard in the background. Handle an empty clipboard, unreadable files, oversized images and multiple results without requesting screen or camera access.

**Acceptance test.** Scan the same fixtures through every source. Verify one action per selection, no browser launch or clipboard change on cancellation, and no retained images, payload logs or scan history.

### M10 — Release readiness

- [ ] Close the remaining [hardware tests](docs/M5-validation.md) and [installation checks](docs/M6-validation.md) on real Macs. Cover Apple silicon, Intel, macOS 14 and the current supported release. Record which combinations actually passed.
- [ ] Test upgrading from v0.1.1, then through the updater. Verify permission recovery, login launch, multiple displays, printed and phone QR codes, camera shutdown and sleep/wake. Document recovery using the last working DMG.
- [ ] Keep prereleases clearly labeled while Gatekeeper blocks normal installation. Revisit paid Developer ID signing with the owner before promising a frictionless public install. No subscription purchase is part of this plan.
- [ ] Prevent development clutter. Use temporary folders for installation tests, eject test DMGs on exit and remove temporary app copies even after failures. Keep release archives deliberate and never delete a user's installed copy or downloads.

**Acceptance test.** A new user can install, complete both scan modes and upgrade using the published instructions. Publish a support matrix and disclose unresolved limitations before calling the release stable.

## 9. Backlog and boundaries

Consider scan-region selection for crowded displays, external camera selection and localization after the core flows pass. Prioritize based on user reports. Keep history, cloud sync, OCR, QR generation, other barcode formats, custom protocol actions and App Store distribution out of this roadmap.

The public repository remains without a license by owner choice. Release builds use `io.github.liziang0415.QRSCAN`. Scanning stays local and usable offline. Update checks are independent of scanning.
