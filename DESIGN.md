# Design

A Mac user invokes the utility while working in other apps, in both daytime and evening lighting. Follow macOS system light/dark appearance.

Use native SwiftUI grouped forms, system typography, semantic text colors, and standard buttons. Reserve accent color for interactive controls. Settings uses a compact fixed-width window with shortcut, permissions, and scan-status sections. Do not add decorative animation. Keep all settings keyboard-accessible and explain disabled future functionality.

Scan results use a compact native panel: a heading, concise status, a selectable text area when appropriate, and Copy, Scan Again, and Close actions. No-code notices dismiss automatically without activating the app. Settings and the menu expose cancellation while capture is running.

For multiple results, dim the frozen displays and outline each code with a numbered button. A thicker yellow outline marks focus. Show the focused domain or text and keyboard hints away from targets. Include a short path for links sharing a host.

The camera window fits the entire unmirrored frame into a 640 × 360 preview. Place numbered targets on the analyzed frame and show the focused preview and actions in a separate footer. Keep text selectable and allow explicit restart after each result.
