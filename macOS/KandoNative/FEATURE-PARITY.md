# Native macOS port — feature parity tracker

A checked item means implemented in the native source. Verification items are separate: code that has not passed a macOS build and behavioural test is not marked verified.

## Implemented in native source (macOS verification pending)

### Native runtime and display handling
- Standalone Swift Package application using SwiftUI/AppKit/Carbon/CoreGraphics/Network/AVFoundation/GameController; no Electron, Chromium, Node.js or embedded web view in the native target.
- Menu-bar accessory application with native Settings and Quit menu.
- Borderless floating radial panel, global Carbon shortcut registration, per-menu shortcuts, duplicate-shortcut cycling and workflow-scoped shortcut inhibition.
- Menu position on the display containing the pointer, normalized fixed-position support and visible-frame clamping.
- Nested radial submenu navigation with parent wedge geometry, anchored mode, and panel movement/restoration for unanchored submenus.
- Apple Silicon arm64 build and app-bundle/DMG packaging script; optional Developer ID signing and notarization configuration.

### Radial menu interaction and input
- Kando-style item bearing and wedge geometry, fixed item angles, pointer-angle hit testing, center dead-zone and press-drag-release selection.
- Nested submenus, return-to-parent behaviour, hover mode, quick-select keys and scroll-wheel action dispatch.
- Arrow-key navigation and Escape/back.
- GameController d-pad/left-stick selection and primary/secondary activation.
- Multi-display selection and window coordinate scaling implemented using AppKit points; physical mixed-DPI/Stage Manager/full-screen validation remains outstanding.
- VoiceOver labels and hints on menu items and center/back action.

### Menu model, conditions and workflows
- Codable Kando v2 menu document, recursive root/button/submenu structure, collections/tags, fixed angles, quick-select workflow keys, fixed positioning, anchored/hover behaviour and JSON import/export.
- Native persistence under `~/Library/Application Support/KandoNative`.
- Application/window-title conditions (case-insensitive substring or regular expressions), screen-area conditions and specificity-based menu selection.
- macOS Accessibility support for focused-window context and targeted window focusing, with an explicit permission prompt.
- All 15 workflow action discriminators are represented and dispatched: close-menu, close-submenu, delay, execute-command, execute-macro, focus-window, inhibit-shortcuts, open-file, open-menu, open-settings, open-uri, set-clipboard, send-websocket-message, send-tcp-message and simulate-hotkey.
- Ordered multi-action workflows, action slots for select/hover/open/activate/scroll-up/scroll-down, per-action parameters, macro JSON editing and quick-select keys are exposed in the settings editor.
- Upstream macOS key mapping is used for global shortcuts and simulated key sequences.

### Themes and sound
- JSON5 parser for the Kando descriptor conventions (comments, unquoted keys, single-quoted strings and trailing commas).
- Discovery of Kando-style `menu-themes/<id>/theme.json5` and `sound-themes/<id>/theme.json5` folders in Application Support.
- Menu theme metadata, color tokens, layer descriptors and CSS files are loaded; recognized color tokens are mapped to native palette colors.
- Sound theme descriptors accept Kando sound-effect objects (`file`, `volume`, `minPitch`, `maxPitch`) and the native simple-file manifest form. Native AVAudioPlayer playback supports per-event volume/pitch range and a global volume setting.
- Native custom JSON palette themes remain supported as well.

### Settings and tests
- Native settings UI for menu creation/selection, names, shortcuts, nested items, icons, fixed angles, menu position, anchored/hover modes, app/window/screen-area conditions, appearance, sound volume and Accessibility permission.
- Editor for all six applicable workflow slots, ordered actions, all 15 action types, action parameters and macro event JSON.
- XCTest coverage for menu schema round-tripping, nested items, workflow slots, 15 action payloads, condition matching, wedge layout and Kando JSON5 theme/sound descriptor parsing.

## Remaining work for full Kando parity

### Runtime and system integration
- [ ] Complete single-instance handoff, URL scheme/custom-menu IPC and observer API.
- [ ] Login-at-startup controls, update channel, release-notification behaviour and achievement notifications/stat tracking.
- [ ] User onboarding/recovery for Accessibility, Input Monitoring and Automation permissions.
- [ ] Verify multi-display hot-plug, mixed-DPI, Stage Manager, full-screen apps and screen-edge behaviour on physical Apple Silicon Macs.
- [ ] Verify the full global-shortcut lifecycle, duplicate/conflict reporting and native shortcut inhibition against Kando behaviour.

### Menu interaction and input
- [ ] Turbo mode, pointer-marking interaction, full gesture recognizer, stylus/tablet-specific paths, touch input and drag-and-drop from Finder into the menu/editor.
- [ ] Match all pointer anchoring, submenu geometry, transitions and animation timings to upstream across edge cases.
- [ ] Full gamepad device/profile mapping, calibration, disconnect/reconnect and accessibility audit.
- [ ] Add native equivalents for all upstream input settings and mouse-button behaviours.

### Menu data, settings and actions
- [ ] v1 settings migration, schema validation, backup/restore, collection/tag management and full menu export/import options.
- [ ] General settings parity (including every preference that affects menu rendering, opening, closing and input).
- [ ] Complete live menu preview and every edit affordance in the upstream settings UX.
- [ ] Verify all 15 actions against upstream semantics, including cancellation, environment isolation, errors, permission prompts and platform-specific edge cases.
- [ ] Full macro event timeline editor; the current editor accepts ordered Kando-format macro JSON.
- [ ] Full application catalog, system icon discovery and icon-theme implementation.

### Themes, localization and release
- [ ] Translate arbitrary Kando CSS/layered HTML theme rendering into equivalent native drawing and layout. Current code loads the descriptor/CSS and maps common color tokens, but does not execute custom CSS/layer compositions.
- [ ] Full upstream icon-theme formats, custom icon assets, theme presets and theme-version compatibility validation.
- [ ] Full upstream sound-event coverage, exact audio mixing and pitch behaviour verification.
- [ ] Localization, achievements, diagnostics, help/about and reset workflows.
- [ ] Developer ID signed/notarized public release, versioning and update feed.

## Verification status

This is an active native implementation, not a complete or release-verified replacement. GitHub Actions runs previously appeared cancelled before job steps; the latest cancelled job has been manually re-run, but no passing macOS result has yet been confirmed. Do not describe this as complete until the arm64 macOS tests/build/package pass and the application is exercised on real Apple Silicon hardware.
