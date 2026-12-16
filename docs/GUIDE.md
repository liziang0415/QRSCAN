# Using QRSCAN v0.1.1

[Download and install](INSTALL.md) · [Test your first scan](../README.md#try-your-first-scan) · [Troubleshooting](#troubleshooting)

## Finding QRSCAN

Open **Finder → Applications → QRSCAN**. Click the QR viewfinder near the clock in the menu bar. This opens a menu with **Scan Screen**, **Cancel Scan**, **Camera Scan**, **Settings** and **Quit QRSCAN**. Closing Settings leaves the app running. Open QRSCAN again from Applications to bring Settings forward.

> [!WARNING]
> A single valid web link opens immediately. Check the source of a code before scanning. A code can lead to a misleading website even when the link is valid.

## Scan a screen

1. Show the code at a readable size with clear space around all four edges. For a saved image, open it in Preview.
2. Press **Control + Shift + Q** once. Release the keys before the next scan. QRSCAN checks all connected displays, including external monitors.
3. If several codes appear, move the pointer over a numbered outline to preview the destination. Click the one you want, or press **Escape** to exit without opening anything.

<img src="M3-picker.png" width="640" alt="Example screen with two numbered codes, the first outlined in yellow and its destination preview along the bottom">

A text result stays available until you close it. Wi-Fi details appear as text. QRSCAN does not join networks or run commands from QR codes. Use care when copying sensitive text to the system clipboard.

## Scan with the camera

Choose **Camera Scan**. Hold a printed code or another device’s screen in front of the built-in MacBook camera. Keep the whole code in the frame and tilt glossy screens to avoid glare.

Capture stops at the first successful result. With several codes, the preview freezes while you choose one. **Scan Again** starts a new capture. Closing or minimizing the camera window stops capture. Starting a screen scan also pauses live camera scanning.

<img src="M4-camera.png" width="560" alt="Simulated camera preview showing two numbered codes and a Cancel button">

## Keyboard shortcuts

| Action | Keys |
| --- | --- |
| Scan all displays from any app | Control + Shift + Q |
| Move between codes | Tab or Shift + Tab |
| Select the focused code | Return |
| Cancel a selection or close a result | Escape |
| Copy a text result | Command + Shift + C |
| Scan again from a result | Command + R |

**Change the shortcut.** Open **Settings → Screen scan shortcut**. Pick a letter by its US keyboard position, select Control or Command and any additional modifiers, then click **Apply shortcut**. If the combination is taken, your previous working shortcut stays active. **Reset to default** restores Control + Shift + Q.

**Launch at login.** In **Settings → Startup**, turn on **Launch QRSCAN at login**. If prompted, use **Open Login Items** to approve it. Keep the app in Applications.

## Troubleshooting

| What you see | What to try |
| --- | --- |
| macOS cannot verify the developer | Follow the [security guidance](INSTALL.md#when-macos-blocks-launch). |
| The app opens but nothing appears in the Dock | Look for the menu-bar icon or reopen the app from Applications. |
| Several QRSCAN copies appear in Spotlight | Eject the installer in Finder. Quit other copies and use the one in Applications. Xcode users may also see build products. |
| The shortcut does nothing | Try **Scan Screen** from the menu. If that works, choose a different shortcut in Settings. Finish any open result or selection first. |
| QRSCAN keeps asking for access | Check [permissions](INSTALL.md#allow-a-scan) for the installed copy. Quit and reopen it after permission changes. |
| No code is found | Enlarge the code and keep all four corners visible. Try the [sample](first-scan.png) on its own. |
| A scan fails or disappears | Keep displays connected and stay in the same Space during a scan. After wake, start a new scan. If one display fails, QRSCAN discards the whole scan. |
| The camera is busy or paused | Close other camera apps, check camera access and choose **Scan Again**. |
| You cannot find the welcome screen or update controls | The published v0.1.1 preview uses a single Settings form and manual updates. Newer designs are in development. |

### Still stuck?

[Search existing issues](https://github.com/liziang0415/QRSCAN/issues) or [report a problem](https://github.com/liziang0415/QRSCAN/issues/new). Include your macOS version, Mac model, QRSCAN version, scan mode and steps to reproduce the problem. Say whether the sample code worked. Issue reports are public. Leave out personal QR codes, private links, clipboard contents and screenshots of sensitive material.
