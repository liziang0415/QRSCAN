# Reliability and performance

Local verification on macOS 27.2.1, Apple Silicon, Xcode 27.2. All 38 XCTest cases passed. The Release executable contains arm64 and x86_64. The Intel build was cross-compiled.

## Reliability coverage

Eight new tests cover access denial and recovery, camera revocation, mode changes, sleep and Space notifications, key repeats, frame scheduling, and login-item approval and failure. Test doubles provide permission and login-item states. The notification tests post events through isolated notification centers. Existing tests also exercise actual Carbon registration conflicts, stale actions, interruption recovery, and AppKit picker events.

When a scan is already active, holding its shortcut cannot start a second one. Suspension resets key state in case the release event is lost. Screen capture requires permission before it pauses a live camera. Switching Spaces or changing displays cancels an in-progress screen capture or picker. Sleep clears both modes and leaves the camera paused after wake.

Startup uses the system login-item status. A pending approval is shown separately from a completed registration. Launch at login is opt-in. The tests never register a real login item.

## Measurements

Run from the repository root with full Xcode selected.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swiftc -O QRSCAN/Detection/QRDetector.swift QRSCAN/Coordination/ScanResult.swift QRSCAN/Capture/CameraCapture.swift scripts/profile.swift -o /tmp/qrscan-m5-profile
/usr/bin/time -l /tmp/qrscan-m5-profile
```

Each row measures 60 warm Vision requests on a synthetic image. ScreenCaptureKit, window presentation, and browser launch are outside these timings.

| Image | Median | 95th percentile |
| --- | ---: | ---: |
| 2880 × 1800 with one QR | 12.99 ms | 20.57 ms |
| 1280 × 720 with one QR | 9.76 ms | 15.69 ms |
| 1280 × 720 blank | 11.69 ms | 18.05 ms |

The benchmark replayed 300 simulated 30 Hz timestamps on a blank 720p frame. With 150 preview frames and 150 Vision requests, the process used 1,011 ms of CPU time. At 150 previews and 75 requests, it used 444 ms. The nominal interval between detection attempts increases from 67 ms to 133 ms. A brief appearance between requests can be missed. These single-run CPU figures cover synthetic processing only. A real camera, scene complexity, device load, and preview rendering will change the result.

For an idle baseline, an isolated copy of the Release app with a temporary bundle identifier ran without scanning. At 3, 13, and 23 seconds, ps reported 0.0% CPU and cumulative CPU time of 0.10 seconds. Resident memory was 77.3–77.4 MiB. This short sample does not establish long-term memory behavior.

## Hands-on matrix

Track results in [issue #8](https://github.com/liziang0415/QRSCAN/issues/8). Record OS, hardware, commit, and observed outcomes.

- [ ] From another app, press and hold the shortcut, release, and press again. Expect one scan per press. Check conflict feedback and retry.
- [ ] Deny and restore both permissions. Check retry after a required relaunch and revocation during capture.
- [ ] Sleep and wake during live capture and selection. Check for no stale action, camera indicator off, and successful manual restart.
- [ ] Test full-screen apps, Space switching, mixed-scale display changes, and unplugging an external monitor during selection. Confirm no stranded windows or background browser action.
- [ ] Use VoiceOver and keyboard-only navigation. Check target numbers, preview announcements, Escape, Shift-Command-C, and Command-R.
- [ ] Measure a physical camera session in Activity Monitor, including camera busy and recovery. Confirm only the chosen QR opens once and memory settles after repeated scans.
- [ ] On an installed build, opt in to login startup, verify startup after login, then disable it and verify removal.
