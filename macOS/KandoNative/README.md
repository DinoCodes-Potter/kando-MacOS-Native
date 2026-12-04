# Kando Native for macOS

A native macOS implementation track for Kando. This is a separate Swift/AppKit application; it does not embed Electron, Chromium, or a web view.

## Current foundation
- SwiftUI application lifecycle with an AppKit menu-bar extra.
- AppKit floating panel for the radial menu.
- Carbon global hotkey registration (Control-Space by default).
- Native radial item layout, hover feedback, and click-to-run actions.
- Initial action adapters for opening URLs and launching applications.
- Apple Silicon builds through Swift Package Manager.

This is the beginning of a native port, not yet a complete feature-equivalent replacement. Kando has a substantial menu/configuration model, action registry, input-method support, themes, sounds, and settings UI. Those need to be ported deliberately rather than retaining the Electron renderer.

## Build
Requires Xcode Command Line Tools and macOS 13 or later.
```sh
cd macOS/KandoNative
swift build -c release
swift run
```
On Apple Silicon, SwiftPM builds arm64 natively for the host architecture.

## Controls
- Control-Space: toggle the example radial menu.
- Click an item: run its action and close the menu.
- Click the Kando status-bar icon: open the menu.

## License
See the repository root `LICENSE.md` and `LICENSES/` for upstream licensing and attribution.
