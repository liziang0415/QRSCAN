# Camera Scan verification

The AVFoundation service uses the built-in camera and requests video access on demand. Milestone 4 ran Vision on at most one frame at a time, capped at 15 samples per second. [Milestone 5](M5-validation.md) separates preview and detection timing. The output drops late frames and the preview stream buffers only the newest frame. A six-second video stall after session startup triggers a retry prompt.

The preview and detector use the same unmirrored image. The view fits the entire image and converts Vision’s bottom-left coordinates into top-left view coordinates, including letterboxing. On detection, the camera stops and the captured image remains in memory until retry, cancellation or close. Screen and camera modes share URL validation and browser routing.

## Local checks

Xcode 27.2 passed all 30 tests and built a universal Release app. Six new tests exercise generated QR images through Vision with a simulated camera source. They cover repeated frames, explicit restart, frozen selection with keyboard input, aspect fitting, denied permission, cancellation during a permission request, screen mode conflicts, and interruption recovery.

The [camera preview](M4-camera.png) was rendered from the SwiftUI view with two synthetic QR codes. Both outlines, the selected path, and the Cancel control were visually checked. No physical camera or real permission prompt was used in automated verification.

## MacBook checks still open

1. Quit any previous build and launch the current app. Choose Camera Scan and grant camera access. Check that the live preview appears.
2. Run `swift scripts/make-fixtures.swift` and display the generated URL image on a phone or print it. Hold it in view. Check exactly one browser tab opens and the camera indicator turns off. Select Scan Again and repeat.
3. Test the text fixture and Copy. Show the multiple-code fixture, move the phone away, then select the second frozen code. Check the browser path ends in `/second`.
4. Start screen scanning during a live preview, minimize or close the camera window, and verify capture stops without a delayed browser action.
5. Check denial, permission recovery, busy camera, and sleep/wake on hardware. Track results in [issue #6](https://github.com/liziang0415/QRSCAN/issues/6).
