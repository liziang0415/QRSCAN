# Milestone 2 validation

## Implemented behavior

- Capture all connected displays with ScreenCaptureKit and decode with Vision off the main actor. Exclude QRSCAN windows from capture.
- Aggregate the complete batch before routing; any capture/detection failure prevents opening partial results.
- Open exactly one valid HTTP/HTTPS URL using the default browser. Preserve non-web or malformed content verbatim in a copyable result panel.
- Keep multiple occurrences separate, including identical payloads on different displays. Retain the immutable images, display geometry, and code bounds until dismissal for the milestone-3 picker. Multiple results never open a link automatically.
- Use session IDs and task cancellation to prevent late results from acting after cancellation, timeout, or a new scan. Ignore repeated triggers while scanning or while an interactive result is open.
- Cancel from Settings or the menu; invalidate active results on display changes. A 20-second deadline provides recovery if capture stalls. System capture calls may finish after cancellation, but their results are ignored.
- Release results on close, cancellation, or retry. A no-code notice dismisses after three seconds without activating the app.

## Automated verification

Local Xcode 27.2 verification passed all 17 tests. The Release universal build succeeded, and `lipo -archs` reports `x86_64 arm64`.

17 tests cover QR fixtures, URL classification, shortcut registration, repeated triggers, cancellation followed by a new scan, late completion, timeout, capture failure, default-browser failure, multiple-display retention, and no-code feedback.

Run the README test command. Test doubles never launch a real browser or require screen capture permission. A failure result represents failure of the whole capture batch, not a successful partial scan.

## Live verification, 2026-12-14 to 2026-12-15

With user-authorized Screen Recording permission, using synthetic QR images displayed in Preview:

| Check | Observed result |
| --- | --- |
| Single URL | Scan Screen opened one Chrome tab at `https://example.com/qrscan-m2-smoke`; app reported successful browser opening |
| Unicode text | Result panel displayed `QRSCAN milestone 2 • 你好` exactly; Copy changed to Copied |
| Two distinct URLs | Panel reported “Found 2 QR codes” and “Nothing was opened”; no arbitrary URL routing |
| No codes | Settings reported “No QR code found”; transient feedback did not block the next scan |
| Result dismissal | Close returned to Settings and enabled Scan Screen again |

These checks used the actual menu/settings scan action, ScreenCaptureKit, Vision, and result UI. Physical global-shortcut delivery remains a milestone-1 hardware check; synthetic key injection did not reliably trigger Carbon hotkeys. Real multi-monitor hardware, Intel runtime, and macOS 14 remain unverified. Cancellation races and partial failures were tested with controlled test doubles, not by disconnecting a real monitor mid-capture.

## Reproduce the live checks

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift scripts/make-fixtures.swift
```

Open one image at a time from `/tmp/codex-qrscan-fixtures` in Preview, keep other QR images off screen, and choose Scan Screen. The URL fixture opens an example.com test path; text and multiple-code fixtures must not launch links. Close test images when finished. The script creates only synthetic images and does not capture the screen.

## API choices

Strict URL parsing uses `URL(string:encodingInvalidCharacters: false)`, with HTTP/HTTPS, host, port, whitespace, and credential checks. Conservative rejection falls back to copying the original text. [Apple reference](https://developer.apple.com/documentation/foundation/url/init%28string%3Aencodinginvalidcharacters%3A%29)

App exclusion uses `SCContentFilter(display:excludingApplications:exceptingWindows:)`. [Apple reference](https://developer.apple.com/documentation/screencapturekit/sccontentfilter)
