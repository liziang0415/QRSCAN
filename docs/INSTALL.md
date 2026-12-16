# Install QRSCAN on macOS

[Back to QRSCAN](../README.md) · [Scanning and troubleshooting](GUIDE.md)

## Choose the right download

Check **Apple menu → About This Mac**. You need macOS 14 Sonoma or later. Both Apple silicon and Intel use the same file. The preview has been launched on Apple silicon. Intel runtime, macOS 14, a fresh Mac installation and physical camera testing still need [hands-on verification](https://github.com/liziang0415/QRSCAN/issues/10).

| File | What to do with it |
| --- | --- |
| [QRSCAN v0.1.1 DMG](https://github.com/liziang0415/QRSCAN/releases/download/v0.1.1/QRSCAN-0.1.1-universal-unnotarized.dmg) | Download this disk image to install the app. |
| [Matching SHA-256 file](https://github.com/liziang0415/QRSCAN/releases/download/v0.1.1/QRSCAN-0.1.1-universal-unnotarized.dmg.sha256) | Save it beside the DMG to check the download. |
| Source code archives | For developers who want to [build the app](DEVELOPMENT.md). |

On the [release page](https://github.com/liziang0415/QRSCAN/releases/tag/v0.1.1), expand **Assets** if the files are hidden. The green **Code** button on the repository homepage downloads source code.

## Verify the download

Save both files in **Downloads** with their original names. Open **Terminal** from **Applications → Utilities**, paste these lines and press Return.

```sh
cd ~/Downloads
shasum -a 256 -c QRSCAN-0.1.1-universal-unnotarized.dmg.sha256
```

Look for `QRSCAN-0.1.1-universal-unnotarized.dmg: OK`. If Terminal cannot find the file, check whether your browser renamed a duplicate or added a file extension. If the check fails, stop and download both files again from the same release.

The checksum tells you whether the downloaded bytes match the published file. This preview has no Apple Developer ID signature or Apple notarization.

## Install and launch

1. If QRSCAN is already running, click its menu-bar icon and choose **Quit QRSCAN**.
2. Double-click the DMG in Downloads. In the window below, drag **QRSCAN** on the left onto **Applications** on the right.
3. Wait for the copy to finish. In the Finder sidebar, click the eject symbol next to **QRSCAN**.
4. Open **Applications** in Finder and double-click **QRSCAN**. Always launch this copy so your shortcut and login item point to the installed app.

<img src="installer.png" width="560" alt="Drag QRSCAN from the mounted disk image to the Applications folder">

## When macOS blocks launch

If macOS says it cannot verify the developer, you can wait for a notarized build or [build from the tagged source](DEVELOPMENT.md). Read [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445).

Only if you trust this download and the checksum matches, try opening the installed copy once, dismiss the verification alert, then go to **System Settings → Privacy & Security**. Under **Security**, look for **Open Anyway** beside QRSCAN and confirm the app name. If your Mac is managed, your administrator may restrict this option.

**Stop if macOS reports malware, damage or that the app will harm your computer.** Leave Gatekeeper enabled.

## Allow a scan

You can use either mode independently. Start the scan first so QRSCAN appears in the relevant permission list.

| If you want to scan | Choose in QRSCAN | Allow under System Settings → Privacy & Security |
| --- | --- | --- |
| A code visible on your Mac | **Scan Screen** | **Screen & System Audio Recording** or **Screen Recording**, depending on macOS |
| A printed code or a phone | **Camera Scan** | **Camera** |

QRSCAN takes one image of each connected display per screen scan. It uses no microphone, Accessibility or Input Monitoring access. After granting access, quit and reopen QRSCAN if prompted and start another scan. Try the [text-only test code](../README.md#try-your-first-scan).

If you denied access earlier, open QRSCAN **Settings → Permissions → Open System Settings** for screen access, or **Open Camera Settings** in the camera window. Enable the installed copy. Return to QRSCAN and click **Refresh** in Settings if the status is stale.

## Update or remove QRSCAN

**Update.** v0.1.1 uses manual updates. Check [GitHub Releases](https://github.com/liziang0415/QRSCAN/releases), read the release notes and verify the new DMG with its own checksum. Quit the old app and repeat the installation steps. Choose **Replace** when Finder asks. Recheck permissions after updating.

**Remove.** In QRSCAN Settings, turn off **Launch QRSCAN at login** if enabled. Choose **Quit QRSCAN** from the menu bar. Move QRSCAN from Applications to Trash, eject any mounted QRSCAN disk and remove the downloaded DMG if you no longer need it. You can also turn off its screen and camera access under Privacy & Security.
