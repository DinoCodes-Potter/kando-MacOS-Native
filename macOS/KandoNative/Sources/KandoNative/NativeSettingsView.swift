import AppKit
import SwiftUI

@MainActor
struct NativeSettingsView: View {
    @ObservedObject private var store = MenuStore.shared
    @ObservedObject private var themeEngine = NativeThemeSoundEngine.shared
    @State private var selectedPath: [Int] = []
    @State private var accessibilityTrusted = MacOSAccessibility.isTrusted()

    private var currentChildren: [KandoMenuItem] { store.children(at: selectedPath) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            Form {
                menuSection
                activationSection
                NativeGeneralSettingsSections()
                appearanceSection
                accessibilitySection
                itemsSection
                compatibilitySection
            }
            .formStyle(.grouped)
            .padding(.horizontal, 8)

            Divider()
            HStack {
                Text(store.statusMessage.isEmpty ? "Settings are saved automatically." : store.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Save") { store.save() }
            }
            .padding(12)
        }
        .frame(minWidth: 660, minHeight: 760)
        .onChange(of: store.selectedMenuIndex) { _ in selectedPath = [] }
        .onAppear {
            accessibilityTrusted = MacOSAccessibility.isTrusted()
            themeEngine.applyGeneralSettings(NativeGeneralSettingsStore.shared.settings)
        }
    }

    private var header: some View {
        HStack {
            Image(systemName: "circle.grid.3x3.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Kando Native").font(.headline)
                Text("Native menu configuration").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Import…") { store.importMenu() }
            Button("Export…") { store.exportSelectedMenu() }
        }
        .padding(16)
    }

    private var menuSection: some View {
        Section("Menu") {
            HStack {
                Picker("Selected menu", selection: $store.selectedMenuIndex) {
                    ForEach(Array(store.document.menus.enumerated()), id: \.offset) { index, menu in
                        Text(menu.root.name).tag(index)
                    }
                }
                Button { store.addMenu(); selectedPath = [] } label: {
                    Image(systemName: "plus")
                }
                .help("Create a menu")
            }

            TextField("Menu name", text: Binding(
                get: { store.currentMenu?.root.name ?? "" },
                set: { store.updateRootName($0) }
            ))

            Toggle("Use fixed menu position", isOn: Binding(
                get: { store.currentMenu?.useFixedPosition ?? false },
                set: { value in store.updateCurrentMenu { $0.useFixedPosition = value } }
            ))
            Toggle("Anchored submenus", isOn: Binding(
                get: { store.currentMenu?.anchored ?? false },
                set: { value in store.updateCurrentMenu { $0.anchored = value } }
            ))
            Toggle("Hover mode", isOn: Binding(
                get: { store.currentMenu?.hoverMode ?? false },
                set: { value in store.updateCurrentMenu { $0.hoverMode = value } }
            ))

            TextField("Global shortcut", text: Binding(
                get: { store.currentMenu?.shortcut ?? "" },
                set: { value in store.updateCurrentMenu { $0.shortcut = value } }
            ))
            Text("Use combinations such as Control+Space or Command+Shift+K. Menus with the same shortcut cycle when it is pressed repeatedly.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var activationSection: some View {
        Section("Activation conditions") {
            TextField("Application name or /regular expression/i", text: Binding(
                get: { store.currentMenu?.conditions?.appName ?? "" },
                set: { store.setAppCondition($0) }
            ))
            TextField("Window title or /regular expression/i", text: Binding(
                get: { store.currentMenu?.conditions?.windowName ?? "" },
                set: { store.setWindowCondition($0) }
            ))

            HStack {
                coordinateField("X minimum", key: "xMin")
                coordinateField("X maximum", key: "xMax")
            }
            HStack {
                coordinateField("Y minimum", key: "yMin")
                coordinateField("Y maximum", key: "yMax")
            }

            Text("Conditional menus are matched when their shortcut is pressed. Reading window titles and focusing specific windows requires macOS Accessibility permission.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var accessibilitySection: some View {
        Section("Accessibility") {
            if accessibilityTrusted {
                Label("Accessibility permission granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Request Accessibility permission") {
                    accessibilityTrusted = MacOSAccessibility.isTrusted(prompt: true)
                }
                Text("Required to read active window titles, match window conditions and focus a specific window. macOS may require enabling Kando Native in System Settings → Privacy & Security → Accessibility.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appearanceSection: some View {
        Section("Appearance and sound") {
            Picker("Menu theme", selection: Binding(
                get: { NativeGeneralSettingsStore.shared.settings.menuTheme },
                set: { value in
                    NativeGeneralSettingsStore.shared.update { $0.menuTheme = value }
                    themeEngine.selectTheme(value)
                }
            )) {
                ForEach(themeEngine.availableThemes) { theme in
                    Text(theme.name).tag(theme.id)
                }
            }

            Picker("Sound theme", selection: Binding(
                get: { NativeGeneralSettingsStore.shared.settings.soundTheme },
                set: { themeEngine.selectSoundTheme($0 == "none" ? nil : $0) }
            )) {
                Text("No sounds").tag("none")
                ForEach(themeEngine.availableSoundThemes) { theme in
                    Text(theme.name).tag(theme.id)
                }
            }

            HStack {
                Text("Sound volume")
                Slider(value: Binding(
                    get: { NativeGeneralSettingsStore.shared.settings.soundVolume },
                    set: { themeEngine.setSoundVolume($0) }
                ), in: 0...1)
                Text("\(Int(NativeGeneralSettingsStore.shared.settings.soundVolume * 100))%")
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
            }

            HStack {
                Button("Reload themes") { themeEngine.reload() }
                Spacer()
                Text("Themes live in Application Support/KandoNative.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Kando menu theme folders (theme.json5 + theme.css): ~/Library/Application Support/KandoNative/menu-themes/<theme-id>/. Kando sound themes (theme.json5 + audio files): ~/Library/Application Support/KandoNative/sound-themes/<theme-id>/. Native palette JSON files remain supported in the themes folder. Kando CSS and layered HTML theme effects are not fully translated to SwiftUI yet.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var itemsSection: some View {
        Section(selectedPath.isEmpty ? "Top-level items" : "Submenu items") {
            if !selectedPath.isEmpty {
                Button { selectedPath.removeLast() } label: {
                    Label("Back to parent menu", systemImage: "arrow.turn.up.left")
                }
            }

            if let activeNode = store.itemOrRoot(at: selectedPath) {
                activeNodeWorkflowEditor(activeNode, at: selectedPath)
            }

            if currentChildren.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "circle.grid.2x2").font(.title2)
                    Text("No items yet").font(.headline)
                    Text("Add an item or submenu below.").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(12)
            }

            ForEach(Array(currentChildren.enumerated()), id: \.offset) { index, item in
                itemEditor(item, at: selectedPath + [index])
            }

            HStack {
                Button { store.addItem(to: selectedPath, submenu: false) } label: {
                    Label("Add item", systemImage: "plus")
                }
                Button { store.addItem(to: selectedPath, submenu: true) } label: {
                    Label("Add submenu", systemImage: "folder.badge.plus")
                }
            }
        }
    }

    private var compatibilitySection: some View {
        Section("Compatibility") {
            Label("Kando JSON import/export", systemImage: "arrow.left.arrow.right")
            Text("The native app preserves Kando menu trees, fixed angles, activation conditions, icon-theme identifiers, and workflow fields during import/export. Unimplemented action types remain in the JSON and are reported if invoked.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func coordinateField(_ title: String, key: String) -> some View {
        TextField(title, text: Binding(
            get: {
                guard let area = store.currentMenu?.conditions?.screenArea else { return "" }
                switch key {
                case "xMin": return area.xMin.map { String($0) } ?? ""
                case "xMax": return area.xMax.map { String($0) } ?? ""
                case "yMin": return area.yMin.map { String($0) } ?? ""
                case "yMax": return area.yMax.map { String($0) } ?? ""
                default: return ""
                }
            },
            set: { store.setScreenAreaCoordinate(key, value: $0) }
        ))
    }

    @ViewBuilder
    private func itemEditor(_ item: KandoMenuItem, at path: [Int]) -> some View {
        let current = store.itemOrRoot(at: path) ?? item
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: Self.symbol(for: current.icon))
                    .frame(width: 22)
                    .foregroundStyle(.secondary)
                TextField("Item name", text: Binding(
                    get: { store.itemOrRoot(at: path)?.name ?? current.name },
                    set: { store.renameItem(at: path, name: $0) }
                ))
                if current.type == .submenu {
                    Button("Edit submenu") { selectedPath = path }
                }
                if !path.isEmpty {
                    Button(role: .destructive) { store.deleteItem(at: path) } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .help("Delete item")
                }
            }

            TextField("Icon (SF Symbol name or theme identifier)", text: Binding(
                get: { store.itemOrRoot(at: path)?.icon ?? current.icon },
                set: { store.setIcon(at: path, icon: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.caption)

            if current.type != .root {
                TextField("Fixed angle in degrees (leave blank for automatic layout)", text: Binding(
                    get: { store.itemOrRoot(at: path)?.angle.map { String($0) } ?? "" },
                    set: { store.setItemAngle(at: path, value: $0) }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.caption)
            }

            ForEach(KandoWorkflowSlot.allCases.filter { $0.isAvailable(for: current.type) }) { slot in
                workflowEditor(slot, at: path)
            }
        }
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private func activeNodeWorkflowEditor(_ item: KandoMenuItem, at path: [Int]) -> some View {
        let slots = KandoWorkflowSlot.allCases.filter { $0.isAvailable(for: item.type) }
        VStack(alignment: .leading, spacing: 9) {
            Text(item.type == .root ? "Root workflows" : "\(item.name) workflows")
                .font(.headline)
            ForEach(slots) { slot in
                workflowEditor(slot, at: path)
            }
        }
    }

    private func workflowEditor(_ slot: KandoWorkflowSlot, at path: [Int]) -> some View {
        let workflow = store.workflow(at: path, slot: slot)
        let actions = workflow?.actions ?? []

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(slot.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    store.addWorkflowAction(at: path, slot: slot)
                } label: {
                    Label("Add action", systemImage: "plus")
                        .labelStyle(.iconOnly)
                }
                .help("Add an action to this workflow")
            }

            TextField("Quick-select key (optional)", text: Binding(
                get: { store.workflow(at: path, slot: slot)?.quickSelectKey ?? "" },
                set: { store.setWorkflowQuickSelect(at: path, slot: slot, value: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.caption)

            if actions.isEmpty {
                Text("No actions configured.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(Array(actions.enumerated()), id: \.offset) { index, _ in
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("Step \(index + 1)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(role: .destructive) {
                            store.removeWorkflowAction(at: path, slot: slot, index: index)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove this action")
                    }
                    actionEditor(at: path, slot: slot, index: index)
                }
                .padding(9)
                .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func actionEditor(at path: [Int], slot: KandoWorkflowSlot, index: Int) -> some View {
        let action = store.workflow(at: path, slot: slot).flatMap { workflow in
            workflow.actions.indices.contains(index) ? workflow.actions[index] : nil
        }
        let type = action?.type ?? "open-uri"

        Picker("Action type", selection: Binding(
            get: {
                store.workflow(at: path, slot: slot).flatMap { workflow in
                    workflow.actions.indices.contains(index) ? workflow.actions[index].type : nil
                } ?? "open-uri"
            },
            set: { store.setWorkflowAction(at: path, slot: slot, index: index, type: $0, value: "") }
        )) {
            Text("Open URL").tag("open-uri")
            Text("Open file").tag("open-file")
            Text("Run command").tag("execute-command")
            Text("Execute macro").tag("execute-macro")
            Text("Focus window").tag("focus-window")
            Text("Delay").tag("delay")
            Text("Inhibit shortcuts").tag("inhibit-shortcuts")
            Text("Open menu").tag("open-menu")
            Text("Open settings").tag("open-settings")
            Text("Copy text").tag("set-clipboard")
            Text("Send TCP message").tag("send-tcp-message")
            Text("Send WebSocket message").tag("send-websocket-message")
            Text("Simulate hotkey").tag("simulate-hotkey")
            Text("Close menu").tag("close-menu")
            Text("Close submenu").tag("close-submenu")
        }

        TextField(actionValuePlaceholder(for: type), text: Binding(
            get: { action?.primaryValue ?? "" },
            set: { value in
                store.setWorkflowAction(at: path, slot: slot, index: index, type: type, value: value)
            }
        ))
        .textFieldStyle(.roundedBorder)

        switch type {
        case "execute-command":
            Toggle("Detached process", isOn: Binding(
                get: { action?.detached ?? true },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.detached = value } }
            ))
            Toggle("Isolated environment", isOn: Binding(
                get: { action?.isolated ?? false },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.isolated = value } }
            ))

        case "focus-window":
            TextField("Window title or /regular expression/i", text: Binding(
                get: { action?.windowName ?? "" },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.windowName = value.isEmpty ? nil : value } }
            ))

        case "send-websocket-message":
            TextField("Message", text: Binding(
                get: { action?.message ?? "" },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.message = value } }
            ))

        case "send-tcp-message":
            TextField("Port", text: Binding(
                get: { action?.port.map { String($0) } ?? "" },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.port = Int(value) } }
            ))
            TextField("Message", text: Binding(
                get: { action?.message ?? "" },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.message = value } }
            ))
            Toggle("Append CRLF newline", isOn: Binding(
                get: { action?.appendNewline ?? false },
                set: { value in store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.appendNewline = value } }
            ))

        case "execute-macro":
            Text("Macro events are an ordered JSON array of keyDown/keyUp events. Existing imported macros are preserved.")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: Binding(
                get: {
                    guard let data = try? JSONEncoder().encode(action?.macro ?? []),
                          let json = String(data: data, encoding: .utf8) else { return "[]" }
                    return json
                },
                set: { value in
                    guard let data = value.data(using: .utf8),
                          let events = try? JSONDecoder().decode([KandoMacroEvent].self, from: data) else {
                        store.statusMessage = "Macro JSON must be an array of keyDown/keyUp events."
                        return
                    }
                    store.updateWorkflowAction(at: path, slot: slot, index: index) { $0.macro = events }
                }
            ))
            .font(.system(.caption, design: .monospaced))
            .frame(minHeight: 70)

        default:
            EmptyView()
        }
    }

    private func actionValuePlaceholder(for type: String) -> String {
        switch type {
        case "open-uri": return "URL"
        case "open-file": return "File or application path"
        case "execute-command": return "Shell command"
        case "execute-macro": return "Macro event JSON below"
        case "focus-window": return "Application name"
        case "delay": return "Delay in seconds"
        case "open-menu": return "Exact configured menu name"
        case "set-clipboard": return "Text to copy"
        case "simulate-hotkey": return "Example: Command+Shift+K"
        case "send-websocket-message": return "WebSocket URL (ws:// or wss://)"
        case "send-tcp-message": return "Host name or address"
        case "open-settings", "inhibit-shortcuts", "close-menu", "close-submenu": return "No parameter required"
        default: return "Action value"
        }
    }

    private static func symbol(for icon: String) -> String {
        let leaf = URL(fileURLWithPath: icon).deletingPathExtension().lastPathComponent
        let map = [
            "internet": "globe", "web": "globe", "folder": "folder", "terminal": "terminal",
            "music": "music.note", "settings": "gearshape", "mail": "envelope",
            "close-menu-item": "xmark", "home": "house", "favorite": "star"
        ]
        if let symbol = map[leaf] { return symbol }
        return NSImage(systemSymbolName: leaf, accessibilityDescription: nil) == nil ? "app" : leaf
    }
}
