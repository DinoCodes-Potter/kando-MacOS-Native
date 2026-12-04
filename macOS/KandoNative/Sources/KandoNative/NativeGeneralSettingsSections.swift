import SwiftUI

@MainActor
struct NativeGeneralSettingsSections: View {
    @ObservedObject private var store = NativeGeneralSettingsStore.shared
    @ObservedObject private var loginItem = NativeLoginItemManager.shared

    var body: some View {
        interactionSection
        radialGeometrySection
        pointerAndGestureSection
        gamepadAndMouseSection
        globalBehaviourSection
        appPreferencesSection
    }

    private var interactionSection: some View {
        Section("Interaction") {
            Toggle("Marking mode (press, drag and release)", isOn: binding(\.enableMarkingMode))
            Toggle("Turbo mode", isOn: binding(\.enableTurboMode))
            Toggle("Confirm hover-mode selections with a click", isOn: binding(\.hoverModeNeedsConfirmation))
            Toggle("Trigger center workflow when a key is released over the center", isOn: binding(\.triggerCenterClickOnKeyRelease))
            Toggle("Keep input focus in the previous app", isOn: binding(\.keepInputFocus))
            Toggle("Close menu when it loses focus", isOn: binding(\.hideOnFocusOut))
            Toggle("Return pointer to its opening position", isOn: binding(\.returnPointerToMenuOpeningPosition))
            Toggle("Warp pointer when required", isOn: binding(\.warpMouse))
        }
    }

    private var radialGeometrySection: some View {
        Section("Radial menu geometry") {
            numericSlider("Center dead zone", value: binding(\.centerDeadZone), range: 0...160, unit: " pt")
            numericSlider("Maximum selection radius (0 = unlimited)", value: binding(\.maxSelectionRadius), range: 0...600, unit: " pt")
            numericSlider("Minimum parent distance", value: binding(\.minParentDistance), range: 40...400, unit: " pt")
            numericSlider("Drag threshold", value: binding(\.dragThreshold), range: 0...80, unit: " pt")
            numericSlider("Fixed marking stroke (0 = adaptive)", value: binding(\.fixedStrokeLength), range: 0...500, unit: " pt")
        }
    }

    private var pointerAndGestureSection: some View {
        Section("Gesture input") {
            numericSlider("Minimum gesture length", value: binding(\.gestureMinStrokeLength), range: 0...500, unit: " pt")
            numericSlider("Minimum gesture turn angle", value: binding(\.gestureMinStrokeAngle), range: 0...90, unit: "°")
            numericSlider("Gesture jitter threshold", value: binding(\.gestureJitterThreshold), range: 0...50, unit: " pt")
            numericSlider("Gesture pause timeout", value: binding(\.gesturePauseTimeout), range: 0...1000, unit: " ms")
        }
    }

    private var gamepadAndMouseSection: some View {
        Section("Gamepad and mouse buttons") {
            Toggle("Enable GameController input", isOn: binding(\.enableGamepad))
            Stepper("Gamepad back button: \(store.settings.gamepadBackButton)  (−1 disables)", value: binding(\.gamepadBackButton), in: -1...32)
            Stepper("Gamepad close button: \(store.settings.gamepadCloseButton)  (−1 disables)", value: binding(\.gamepadCloseButton), in: -1...32)

            Picker("Right mouse button", selection: binding(\.rightMouseButtonBehavior)) {
                Text("Do nothing").tag("nothing")
                Text("Close menu").tag("close")
                Text("Select parent").tag("select-parent")
                Text("Select hovered item").tag("select")
            }
            Picker("Middle mouse button", selection: binding(\.middleMouseButtonBehavior)) {
                Text("Do nothing").tag("nothing")
                Text("Close menu").tag("close")
                Text("Select parent").tag("select-parent")
                Text("Select hovered item").tag("select")
            }
        }
    }

    private var globalBehaviourSection: some View {
        Section("Shortcuts, animation and sound") {
            Picker("Repeated menu shortcut", selection: binding(\.sameShortcutBehavior)) {
                Text("Do nothing").tag("nothing")
                Text("Close menu").tag("close")
                Text("Re-open at pointer").tag("re-open")
                Text("Cycle from first menu").tag("cycle-from-first")
                Text("Cycle from most recent").tag("cycle-from-recent")
            }
            TextField("Toggle all shortcuts (optional)", text: binding(\.toggleShortcutsShortcut))
            Toggle("Enable menu animations", isOn: binding(\.enableMenuAnimations))
            Toggle("Enable pointer-reactive theme effects", isOn: binding(\.enablePointerReactiveEffects))
            Toggle("Draw selection wedges", isOn: binding(\.enableSelectionWedges))
            Toggle("Show quick-select key labels", isOn: binding(\.drawQuickSelectKey))
            Toggle("Underline quick-select key in labels", isOn: binding(\.underlineQuickSelectKey))
            numericSlider("Fade-in duration", value: binding(\.fadeInDuration), range: 0...500, unit: " ms")
            numericSlider("Fade-out duration", value: binding(\.fadeOutDuration), range: 0...500, unit: " ms")
        }
    }

    private var appPreferencesSection: some View {
        Section("Application preferences") {
            Toggle("Launch Kando Native at login", isOn: Binding(
                get: { loginItem.isEnabled },
                set: { loginItem.setEnabled($0) }
            ))
            Text(loginItem.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Language (auto or locale identifier)", text: binding(\.locale))
            Toggle("Check for updates", isOn: binding(\.enableVersionCheck))
            Toggle("Enable achievements", isOn: binding(\.enableAchievements))
            Toggle("Achievement notifications", isOn: binding(\.enableAchievementNotifications))
            Toggle("Use macOS Command-comma shortcut for Settings", isOn: binding(\.useDefaultOsShowSettingsHotkey))
            Picker("Settings appearance", selection: binding(\.settingsWindowColorScheme)) {
                Text("System").tag("system")
                Text("Light").tag("light")
                Text("Dark").tag("dark")
            }
            Picker("Menu-bar icon", selection: binding(\.trayIconFlavor)) {
                Text("Colour").tag("color")
                Text("Light").tag("light")
                Text("Dark").tag("dark")
                Text("Black").tag("black")
                Text("White").tag("white")
                Text("Hidden").tag("none")
            }
            Toggle("Lazy menu initialization", isOn: binding(\.lazyInitialization))
            numericSlider("Menu zoom factor", value: binding(\.zoomFactor), range: 0.5...2.0, unit: "×")
        }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<NativeGeneralSettings, Value>) -> Binding<Value> {
        Binding(
            get: { store.settings[keyPath: keyPath] },
            set: { newValue in
                store.update { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private func numericSlider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                Spacer()
                Text("\(value.wrappedValue, specifier: "%.0f")\(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}
