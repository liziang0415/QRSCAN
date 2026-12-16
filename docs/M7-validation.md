# M7 Settings verification

Local testing on Apple silicon with macOS 27.2.1 and Xcode 27.2. The [welcome screen](settings/welcome.png), [General](settings/general.png), [Permissions](settings/permissions.png) and [About](settings/about.png) screenshots use real SwiftUI windows with isolated preferences and simulated access and login states.

The XCTest suite covers first-launch persistence, upgrade behavior, synthetic AppKit key events, invalid combinations, repeated keys, cancellation, tab changes, Carbon registration conflicts, shortcut restoration, denial, revocation and explicit retry. The tests use isolated defaults and do not request real permissions or change Login Items.

The Liquid Glass build uses native SwiftUI glass buttons and GlassEffectContainer. Compare the earlier-system fallback with the screenshots for usability. Check Reduce Transparency with the window active. Track manual verification in [issue #13](https://github.com/liziang0415/QRSCAN/issues/13).

## Manual acceptance still open

- [ ] In a fresh account, verify Set Up Later, close and Escape leave both permissions untouched. Test each scan choice separately. Confirm only the corresponding system prompt appears.
- [ ] Upgrade an installed 0.1.1 build. Confirm setup is skipped and the saved shortcut and login selection survive. Test a real login and relaunch.
- [ ] On a 1280 × 800 display, navigate each page with keyboard navigation and VoiceOver in light and dark modes. Check focus order, error announcements and scrolling with pending login approval.
- [ ] Press Command-R in General, try an invalid combination and Escape, then register a free combination. Verify the shortcut works from another app after relaunch and Reset to Default restores Control-Shift-Q.
- [ ] Deny and restore both permissions in System Settings. Confirm the right row updates on return and no scan starts until requested. Retry both modes, including relaunch when requested by macOS, and check menu cancellation.
