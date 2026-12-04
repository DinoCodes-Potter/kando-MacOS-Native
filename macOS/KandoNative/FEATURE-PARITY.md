# Native macOS port — feature parity tracker

This is the acceptance checklist for a genuine Kando replacement. A checked item means implemented and verified, not just scaffolded.

## Runtime and macOS integration
- [x] Standalone Swift Package target; no Electron, Chromium, Node.js, or embedded web view in the native target.
- [x] Menu-bar extra and accessory application lifecycle foundation.
- [x] AppKit floating-panel foundation.
- [ ] Multi-display selection, scaling, full-screen and Stage Manager behaviour.
- [ ] Pointer-origin/fixed positioning and display work-area clamping.
- [ ] Editable global shortcuts, duplicate handling and shortcut inhibition.
- [ ] Login items, single-instance handling, IPC/URL scheme, updates and notifications.
- [ ] Accessibility permission onboarding and recovery.

## Menu interaction and rendering
- [ ] Exact annular wedge geometry, pointer-angle selection, dead-zone, wedge separators and custom angles.
- [ ] Nested submenus, anchored mode, back/close behaviour and menu cycling.
- [ ] Turbo mode, quick-select, keyboard navigation, hover and wheel workflows.
- [ ] Pointer, stylus, touch/gesture and game-controller input.
- [ ] File/app drag-and-drop into menus and editor.
- [ ] Animation parity, reduced-motion support, sounds and haptics.
- [ ] VoiceOver and accessibility labels.

## Menu data and workflows
- [ ] Complete v1/v2 settings compatibility, validation, migrations, backups, collections, tags and conditions.
- [ ] All actions: close menu/submenu, delay, command/macro, focus window, inhibit shortcuts, open file/menu/settings/URI, clipboard, TCP, WebSocket and hotkey simulation.
- [ ] Context placeholders for active app/window and pointer position.
- [ ] Workflow sequencing, cancellation, timeouts and error reporting.

## Settings and customisation
- [ ] Complete native menu editor, tree editing, item properties, action editor and live previews.
- [ ] General settings, shortcut and condition editors, import/export and reset.
- [ ] Menu/sound/icon theme browsers, system app icons and theming parity.
- [ ] File associations, localization, achievements, about/help and diagnostics.

## Quality and release
- [ ] Unit, UI, accessibility and interaction tests.
- [ ] Behavioural comparison against upstream on supported macOS versions.
- [ ] arm64 release build, signed/notarized app, DMG and update channel.

## Current status
The Swift target is an early prototype, not a feature-complete replacement. It must not be described as finished until the applicable items above are implemented and verified on macOS hardware.