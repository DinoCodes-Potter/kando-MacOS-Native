# Native macOS port — feature parity tracker

A checked item means implemented and verified on a macOS runner or device. Source code that has not passed the native build is not marked complete.

## Implemented in code; macOS verification pending

- Standalone Swift Package application using SwiftUI/AppKit/Carbon/CoreGraphics/Network/GameController; no Electron, Chromium, Node.js or embedded web view in this target.
- Menu-bar accessory application and floating radial panel.
- Per-menu Carbon shortcuts, shared-shortcut cycling and workflow-scoped shortcut inhibition.
- Radial wedge layout, angle-based pointer hit testing, drag-from-centre selection, nested submenu navigation and fixed-position/display-aware placement.
- Arrow-key navigation, quick-select key dispatch, scroll-wheel workflow dispatch and GameController d-pad/primary/back input.
- App-name/window-title/screen-area condition matching with case-insensitive substrings and regular expressions.
- Codable Kando menu and workflow model, Kando JSON import/export, nested menu editing and persistence.
- Workflow dispatch for all 15 action discriminators in the upstream v2 schema, including sequence stop-on-error, shortcut finalization, active-window placeholders, Accessibility window focus, clipboard, commands/macros and TCP/WebSocket messages.
- Native JSON palette theme loader and sound-manifest playback engine, with menu-view hooks.
- VoiceOver names/hints on radial sectors and Accessibility permission prompt in settings.
- Native settings controls for menu shortcuts, fixed position, anchored/hover modes, application/window/screen-area conditions, basic item actions, and theme/sound selection.
- Arm64 app-bundle and DMG packaging script, optional Developer ID signing and notarization using environment-provided credentials.
- Unit tests for menu schema compatibility, wedge geometry, conditional matching and the 15 action payload types.
- GitHub Actions workflow for arm64 macOS build, tests and packaging.

## Remaining parity work

### Runtime and system integration
- [ ] Build/test the current branch on the macOS CI runner; fix all compiler, linker and test failures.
- [ ] Validate mixed-DPI multi-display, Stage Manager, full-screen apps, display hot-plug and screen-edge behaviour on physical Macs.
- [ ] Login items, single-instance handoff, URL scheme/IPC observer API, update channel and achievement notifications.
- [ ] Complete user permission onboarding and recovery for Accessibility, input monitoring and automation permissions.

### Menu interaction
- [ ] Reproduce upstream pointer anchoring and submenu geometry/timings exactly, including all edge cases.
- [ ] Turbo mode, pointer marking, gesture recognition, stylus-specific behaviour, touch input and file/app drag-and-drop.
- [ ] Full controller profiles, gamepad calibration, keyboard quick-select parity and wheel behaviour validation.
- [ ] Animation parity, reduced-motion behaviour, all sound events, haptics and accessibility navigation audit.

### Data, actions and settings
- [ ] v1-to-v2 settings migration, schema validation, automatic backup/restore, collection/tag editor and complete import/export flows.
- [ ] Verify each action against upstream semantics and permission/error behaviour; macro event editor and complete keymap parity remain unfinished.
- [ ] Complete native settings editor for every workflow slot (select/open/hover/scroll/activate), every action parameter, condition presets and live menu preview.
- [ ] Full general settings parity, system icon catalog and custom icon packs.

### Themes and release
- [ ] Convert/render upstream Kando CSS/layered themes, theme presets, icon-theme metadata and sound-theme formats rather than only the native JSON palette/manifest format.
- [ ] Localization, file associations, achievements, diagnostics, help/about and reset flows.
- [ ] Developer ID signed and notarized release verified with real signing credentials; release versioning and update feed.

## Current status

This is an active native port, not yet a feature-complete or verified Kando replacement. GitHub Actions runs observed for this branch are cancelled before executing any job steps, so there is currently no compiler/test result or built app artifact to validate. Do not describe it as finished until remaining work is implemented, a macOS CI run passes, and behaviour is tested on Apple Silicon hardware.
