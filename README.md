# QRSCAN for Mac

Read a QR code on your screen without reaching for your phone. Press **Control + Shift + Q** to scan all connected displays, or choose **Camera Scan** in the menu bar to read a printed code or one on another device.

**[Download QRSCAN v0.1.1 for Mac (.dmg, 2.6 MB)](https://github.com/liziang0415/QRSCAN/releases/download/v0.1.1/QRSCAN-0.1.1-universal-unnotarized.dmg)** · [Checksum](https://github.com/liziang0415/QRSCAN/releases/download/v0.1.1/QRSCAN-0.1.1-universal-unnotarized.dmg.sha256) · [Release notes](https://github.com/liziang0415/QRSCAN/releases/tag/v0.1.1)

Requires **macOS 14 Sonoma or later**. One download covers Apple silicon and Intel. You can install it without Xcode.

> [!IMPORTANT]
> This preview is ad hoc signed and has no Apple notarization. macOS may block it. [Read the installation and security guide](docs/INSTALL.md) before opening it.

## Install

1. Download the **DMG** above. [Verify the download](docs/INSTALL.md#verify-the-download) with the matching checksum.
2. Open the DMG and drag **QRSCAN** onto **Applications**. Eject the QRSCAN disk in Finder.
3. Open **Finder → Applications → QRSCAN**. Look for the QR viewfinder near the clock in your Mac’s menu bar. Settings opens on first launch.

<img src="docs/installer.png" width="560" alt="Finder window with QRSCAN on the left and the Applications shortcut on the right">

[Mac won’t open QRSCAN?](docs/INSTALL.md#when-macos-blocks-launch) · [Can’t find the app?](docs/GUIDE.md#finding-qrscan) · [Permission help](docs/INSTALL.md#allow-a-scan)

## Try your first scan

**Use trusted codes.** If QRSCAN finds one web link, it opens the link automatically in your default browser. The sample below contains only text.

1. Keep this code visible. Hide any other QR codes on your displays.
2. Press **Control + Shift + Q** (⌃⇧Q), or click the menu-bar icon and choose **Scan Screen**.
3. If prompted, allow screen recording for QRSCAN. Reopen the app if macOS asks, then scan again.

<img src="docs/first-scan.png" width="186" alt="Test QR code containing the plain text QRSCAN works!">

You should see **QR content** with the text `QRSCAN works!`. Choose **Copy** or **Close**. [Open the sample at full size](docs/first-scan.png) if needed.

**Prefer the camera?** Open this page on your phone. On your Mac, choose **Camera Scan**, allow camera access and hold the sample up to the built-in camera. Camera mode works without screen recording access.

## What happens after a scan?

| QRSCAN finds | What happens |
| --- | --- |
| One valid HTTP or HTTPS link | Your default browser opens it once. |
| Text, Wi-Fi details or another type of link | A result window lets you read and copy it. |
| Several codes | Click a numbered outline, or use Tab and Return. Escape cancels. |
| No code | Enlarge the code, keep the full square visible and try again. |

QRSCAN processes images on your Mac. It keeps no scan history and saves no screenshots or camera frames. Opening a link takes you to the website in your browser.

**[User guide and troubleshooting](docs/GUIDE.md)** · [Update or remove QRSCAN](docs/INSTALL.md#update-or-remove-qrscan) · [Report a problem](https://github.com/liziang0415/QRSCAN/issues/new)

## For developers

This page describes the downloadable **v0.1.1** preview. The default branch still contains the original diagnostic prototype. To build the scanner described here, use the [v0.1.1 source](https://github.com/liziang0415/QRSCAN/tree/v0.1.1) and [build instructions](docs/DEVELOPMENT.md). See [Contributing](CONTRIBUTING.md) for the review process.
