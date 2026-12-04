# Kando Native for macOS

A native Swift/AppKit implementation of Kando's radial-menu concept. The native target is a standalone macOS application and does not embed Electron, Chromium, Node.js or a web view.

## Native functionality currently implemented

- SwiftUI application lifecycle, AppKit menu-bar extra, native Settings window and status-item menu.
- Borderless floating radial panel positioned on the display containing the pointer, with visible-frame clamping and normalized fixed-position support.
- Carbon global shortcuts for configured menus, menu cycling for shared shortcuts, conditional menu matching and workflow-scoped shortcut inhibition.
- Radial wedge geometry, fixed item angles, pointer-angle selection, click and press-drag-release interaction, nested submenus, anchored mode and unanchored submenu positioning.
- Hover mode, quick-select workflow keys, scroll-wheel workflow dispatch, arrow-key navigation, Escape/back and GameController d-pad/left-stick/primary/secondary controls.
- Recursive Kando v2 menu model and JSON import/export, including menu conditions, collections/tags, action workflows and quick-select keys.
- All 15 Kando v2 action kinds are represented in the native workflow dispatcher: close-menu, close-submenu, delay, execute-command, execute-macro, focus-window, inhibit-shortcuts, open-file, open-menu, open-settings, open-uri, set-clipboard, send-websocket-message, send-tcp-message and simulate-hotkey.
- Ordered multi-action workflows and every item workflow slot (select, hover, open, activate, scroll-up and scroll-down) are editable in native Settings, including action arguments and Kando-format macro JSON.
- macOS Accessibility APIs provide app/window context, condition matching and window focus support. VoiceOver labels and hints are attached to radial sectors.
- Kando-style JSON5 menu and sound theme descriptors are discovered from Application Support. Common menu color tokens are mapped to native palette colors; sound themes use AVAudioPlayer with per-effect volume and pitch settings.
- Arm64 app-bundle and DMG packaging script with optional Developer ID signing/notarization via environment-provided credentials.

## Build and package

Requires macOS 13 or later and Xcode Command Line Tools.

```sh
cd macOS/KandoNative
swift test --triple arm64-apple-macosx13.0
swift build -c release --triple arm64-apple-macosx13.0
./scripts/build-app.sh
open "build/Kando Native.app"
```

The build script creates `build/Kando Native.app` and `dist/Kando-Native-arm64.dmg`. Without `CODESIGN_IDENTITY`, it uses an ad-hoc signature. For Developer ID signing and notarization, set `CODESIGN_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID` and `APPLE_APP_PASSWORD` in the build environment. Never store signing credentials in the repository.

**Verification status:** The GitHub Actions workflow is configured for arm64 tests, packaging and artifact upload. Previous runs were cancelled before steps began. The most recent cancelled job was re-run, but no successful macOS result or build artifact has yet been confirmed. This branch is not release-ready until CI passes and the app is tested on Apple Silicon hardware.

## Importing upstream Kando themes

Create the following directories:

- `~/Library/Application Support/KandoNative/menu-themes/`
- `~/Library/Application Support/KandoNative/sound-themes/`

Copy each upstream menu theme folder (containing `theme.json5` and `theme.css`) into `menu-themes/`. Copy each upstream sound theme folder (containing `theme.json5` and its audio files) into `sound-themes/`.

The native loader reads Kando JSON5 descriptors, theme metadata and layer definitions. It maps common theme color tokens to native radial-menu colors. **Arbitrary Kando CSS selectors, layered HTML composition and theme-specific layout/animation are not yet translated to native SwiftUI**, so visually complex upstream themes will not look identical yet.

The sound loader supports the upstream effect dictionary with `file`, `volume`, `minPitch` and `maxPitch` values and a global volume control.

Native palette JSON files are also accepted in:

`~/Library/Application Support/KandoNative/themes/`

## Controls

- Each configured menu shortcut is registered through Carbon. Menus sharing a shortcut cycle on repeated presses.
- Left-click the menu-bar icon to toggle the radial menu; right-click it for Settings and Quit.
- Click a wedge to run its configured workflow. Click a submenu wedge to enter it; the center/Escape/secondary gamepad button returns to the parent.
- Press in the center, drag into a wedge and release to select it.
- Use arrow keys or a connected GameController to navigate.
- Configure `quickSelectKey` in a button's `selectWorkflow` or submenu's `openWorkflow` to enable keyboard quick-select.

## Remaining parity work

The native implementation is still incomplete compared with upstream Kando. Remaining work includes turbo mode, pointer marking, gestures, stylus/touch input, Finder drag-and-drop, full general-settings and collection/tag UX, v1 migrations, icon-theme/system app catalog, exact CSS/layer theme rendering, localization, achievements, update/IPC/login integration and full release verification. See [FEATURE-PARITY.md](FEATURE-PARITY.md) for the detailed acceptance checklist.

The upstream [Kando repository](https://github.com/kando-menu/kando) remains the behaviour and file-format reference. Review the repository's root licensing files before redistributing upstream-derived assets.
