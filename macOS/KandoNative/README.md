# Kando Native for macOS

A native Swift/AppKit implementation track for Kando. The native target is a standalone macOS application; it does not embed Electron, Chromium, Node.js or a web view.

## Current native implementation

- SwiftUI application lifecycle, AppKit menu-bar extra and a right-click menu for Settings and Quit.
- Transparent floating panel positioned on the display containing the pointer, with clamping to that display's visible work area and optional fixed normalized position.
- System-wide Carbon shortcut registration for configured menus; menus sharing a shortcut cycle, and conditional menus are prioritized by matching app/window/screen context.
- Native radial wedge geometry, calculated item angles, hover and click selection, press-drag-release from the centre, nested submenus and centre-to-parent navigation.
- Native keyboard arrow navigation and Escape/back, quick-select key dispatch, scroll-wheel workflow dispatch and GameController d-pad/select/back input.
- Codable Kando v2 menu/workflow model, nested menu JSON import/export, and persistence in `~/Library/Application Support/KandoNative/menus.json`.
- Conditional menu matching for app-name/window-title substrings or regular expressions and cursor screen-area limits. Reading the focused window and focusing a specific window requires macOS Accessibility permission.
- Workflow dispatcher for all 15 action discriminators in the current Kando v2 schema: close-menu/submenu, delay, command, macro, focus-window, inhibit-shortcuts, open-file/menu/settings/URI, clipboard, TCP, WebSocket and hotkey simulation.
- Initial native JSON palette theme loader and sound-theme manifest playback engine.
- Native settings controls for menus, shortcuts, nested items, item icons, common action parameters, menu conditions, fixed/anchored/hover behaviour, screen-area conditions, theme and sound selection, and Accessibility permission prompting.
- VoiceOver labels/hints on radial sectors.
- Arm64 app-bundle and DMG packaging script, with optional Developer ID signing and notarization when credentials are provided through environment variables.
- XCTest coverage for Kando JSON compatibility, menu geometry, conditional matching and the 15 action payload shapes. A macOS CI workflow builds, tests and packages the arm64 target.

## Build and package

Requires macOS 13 or later and Xcode Command Line Tools.

```sh
cd macOS/KandoNative
swift test --triple arm64-apple-macosx13.0
swift build -c release --triple arm64-apple-macosx13.0
./scripts/build-app.sh
open "build/Kando Native.app"
```

The build script creates `build/Kando Native.app` and `dist/Kando-Native-arm64.dmg`. Without a signing identity it uses an ad-hoc signature. For Developer ID signing and notarization, set `CODESIGN_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID` and `APPLE_APP_PASSWORD` in the build environment. Never store these credentials in the repository.

**Verification status:** the macOS Actions workflow is configured to run tests and packaging, but the observed runs for this branch have been cancelled before any job step starts. There is no verified app build or downloadable CI artifact yet. Do not treat the branch as release-ready until a run completes successfully and the app is exercised on a real Mac.

## Theme and sound manifests

Menu palette themes are JSON files in:

`~/Library/Application Support/KandoNative/themes/`

A theme contains `id`, `name`, and hex colour fields `background`, `center`, `wedge`, `selectedWedge`, `separator`, `text`, `selectedText`.

Sound theme manifests are JSON files in:

`~/Library/Application Support/KandoNative/sound-themes/`

Each manifest contains `id`, `name`, and a `sounds` dictionary mapping event names (for example `hover`, `select`, `submenu`, `open`) to files in the matching theme subdirectory.

These are native starter formats; arbitrary upstream Kando CSS/layered theme packages and its full sound-theme format are not yet rendered.

## Controls

- Each configured menu shortcut is registered through Carbon. Menus sharing one shortcut cycle on repeated presses.
- Left-click the menu-bar icon to toggle the radial menu; right-click it for Settings and Quit.
- Click a wedge to run its configured action. Click a submenu wedge to enter it; click the centre or press Escape to return.
- Press in the centre, drag into a wedge and release to select it.
- Use arrow keys or a connected GameController d-pad to move selection, A/primary to activate and B/secondary to go back.
- Configure `quickSelectKey` in a menu item's select workflow to enable keyboard quick-select.

## Compatibility status

This is not yet a complete or macOS-verified feature-equivalent replacement for Kando. Remaining work includes validating the native build and behaviour on real Macs, full settings/action-slot editing, v1 schema migration, advanced turbo/gesture/touch/stylus input, drag-and-drop, full upstream theme and icon packs, complete general settings, IPC/updates/login integration, and a signed/notarized public release. See [FEATURE-PARITY.md](FEATURE-PARITY.md) for the exact acceptance checklist.

The upstream [Kando repository](https://github.com/kando-menu/kando) is the behavioural and schema reference. See the repository root licensing files for upstream attribution and license details.
