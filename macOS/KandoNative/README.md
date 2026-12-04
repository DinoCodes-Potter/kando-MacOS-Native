# Kando Native for macOS

A native macOS implementation track for Kando. This is a separate Swift/AppKit application; it does not embed Electron, Chromium, or a web view.

## Current implementation

- SwiftUI lifecycle and native AppKit menu-bar extra, with a right-click menu for Settings and Quit.
- Transparent floating AppKit panel positioned around the current pointer.
- System-wide Carbon shortcut registration for all configured menu shortcuts; menus sharing a shortcut cycle when it is pressed repeatedly.
- Native radial wedges with hover, click selection, and press-drag-release from the center.
- Nested submenus, center-to-parent navigation, and switching between configured menus.
- Kando v2 settings/menu JSON import and single-menu export.
- Automatic persistence in `~/Library/Application Support/KandoNative/menus.json`.
- Native settings editor for menu names, shortcuts, nested items, SF Symbol names, and common action values.
- Native workflow execution for opening URLs/files/apps, executing shell commands, clipboard text, menu switching, launching settings, focusing a running app by name, WebSocket/TCP messages, and basic keyboard macro/hotkey events.
- Arm64 release build and ad-hoc signed `.app` packaging script.

## Build and package

Requires macOS 13 or later and Xcode Command Line Tools.

```sh
cd macOS/KandoNative
swift test
swift build -c release --triple arm64-apple-macosx13.0
./scripts/build-app.sh
open "build/Kando Native.app"
```

The packaging script creates an Apple Silicon `.app` bundle and applies an ad-hoc signature. It is not Developer ID signed or notarized. The GitHub Actions workflow runs the Swift compatibility tests and arm64 packaging on a macOS runner; a green run is required before treating the build as verified.

## Controls

- Each configured menu shortcut is registered through Carbon. Menus sharing one shortcut cycle on repeated presses.
- Left-click the menu-bar icon to toggle the radial menu.
- Right-click the menu-bar icon for Settings and Quit.
- Click a wedge to run its configured action. Click a submenu wedge to enter it; click the center to return to the parent.
- Press in the center, drag into a wedge, and release to select it.

## Compatibility status

This is not yet a complete feature-equivalent replacement for Kando. The Codable menu model is based on Kando's versioned schema and preserves menu trees, menu conditions, theme identifiers, and workflow action fields on import/export. Native execution is implemented for common workflows, but exact parity still requires full action semantics (including workflow inhibition/finalization), all Kando theme CSS/layers/icon packs, sound themes, drag-and-drop, touch/stylus/gamepad input, advanced pointer marking/turbo modes, along with remaining system-integration and accessibility work. The current native visual theme is an initial implementation rather than a renderer for arbitrary Kando themes.

The upstream project's menu schema is the compatibility reference. See the original [Kando repository](https://github.com/kando-menu/kando) and the root licensing files for upstream attribution and license details.
