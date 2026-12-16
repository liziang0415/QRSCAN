# Design

A Mac user invokes the utility while working in other apps, in both daytime and evening lighting. Follow macOS system light/dark appearance.

Use native SwiftUI grouped forms, system typography, semantic text colors, and standard buttons. Reserve accent color for interactive controls. The 500 × 372 Settings window uses three labeled navigation buttons. On macOS 26 and later, use native Liquid Glass for navigation and primary actions. Keep text and forms on a quiet background. Respect Reduce Transparency, light and dark appearances, and system accent colors. Use native bordered controls on earlier systems. General groups a single shortcut recorder and login toggle. Permissions gives each source a purpose, text status and at most one action. About shows version, build, privacy and release notes. Keep actions keyboard-accessible and hide unavailable features.

The first launch offers Scan Screen, Camera Scan and Set Up Later. Explain automatic link opening before the user chooses. Reopening the app after setup shows Settings. Only deliberate scan or access actions may request permission.

Scan results use a compact native panel: a heading, concise status, a selectable text area when appropriate, and Copy, Scan Again, and Close actions. No-code notices dismiss automatically without activating the app. The menu shows scanning progress and Cancel Scan. Keep live scan feedback out of Settings.

For multiple results, dim the frozen displays and outline each code with a numbered button. A thicker yellow outline marks focus. Show the focused domain or text and keyboard hints away from targets. Include a short path for links sharing a host.

The camera window fits the entire unmirrored frame into a 640 × 360 preview. Place numbered targets on the analyzed frame and show the focused preview and actions in a separate footer. Keep text selectable and allow explicit restart after each result.
