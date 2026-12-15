# Multiple-code picker verification

The picker uses one borderless AppKit window per captured display. Display IDs match frames to screens. Vision bounds map directly to unflipped window coordinates in points. The screen origin is applied once when placing the window.

The picker uses the capture frame ID and occurrence index to select a result. It dismisses all windows before routing the original payload. Escape, app deactivation, and screen configuration changes cancel selection. A mismatch during setup produces a retry prompt.

## Automated checks

The local suite passed all 24 tests. New coverage includes AppKit hit testing, hover focus, button activation, keyboard events, forward and reverse wrapping, Escape, stale selections, display mismatches, and window teardown before routing. Geometry tests cover negative origins, portrait layouts, and 1× and 2× sizes.

The image below was rendered from the picker using a synthetic two-code image decoded by Vision. Both outlines and the focused path were visually checked.

![Picker showing two links on the same host](M3-picker.png)

## Hands-on checks still open

1. Use the README fixture on a Retina display and a second display with different scaling. Check that the numbered outlines align with both codes, including on a screen above or left of the primary display.
2. Click the second target and verify exactly one browser tab opens at the selected path. Repeat with Tab, Shift-Tab, and Return.
3. Press Escape, switch apps, or disconnect a display during selection. Check that all windows disappear and no link opens.
4. Check full-screen Spaces, physical shortcut delivery, and VoiceOver announcements on hardware. Automated tests use offscreen windows and synthetic events.
