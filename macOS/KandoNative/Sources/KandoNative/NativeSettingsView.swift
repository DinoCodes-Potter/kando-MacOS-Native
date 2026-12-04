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
                get: { themeEngine.theme.id },
                set: { themeEngine.selectTheme($0) }
            )) {
                ForEach(themeEngine.availableThemes) { theme in
                    Text(theme.name).tag(theme.id)
                }
            }

            Picker("Sound theme", selection: Binding(
                get: { themeEngine.soundTheme?.id ?? "none" },
                set: { themeEngine.selectSoundTheme($0 == "none" ? nil : $0) }
            )) {
                Text("No sounds").tag("none")
                ForEach(themeEngine.availableSoundThemes) { theme in
                    Text(theme.name).tag(theme.id)
                }
            }

            HStack {
                Button("Reload themes") { themeEngine.reload() }
                Spacer()
                Text("Themes live in Application Support/KandoNative.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Native theme JSON files: ~/Library/Application Support/KandoNative/themes. Sound theme JSON and audio files: ~/Library/Application Support/KandoNative/sound-themes. This does not yet render arbitrary upstream Kando CSS themes.")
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: Self.symbol(for: item.icon))
                    .frame(width: 22)
                    .foregroundStyle(.secondary)
                TextField("Item name", text: Binding(
                    get: { store.item(at: path)?.name ?? item.name },
                    set: { store.renameItem(at: path, name: $0) }
                ))
                if item.type == .submenu {
                    Button("Edit submenu") { selectedPath = path }
                }
                Button(role: .destructive) { store.deleteItem(at: path) } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Delete item")
            }

            TextField("Icon (SF Symbol name or theme identifier)", text: Binding(
                get: { store.item(at: path)?.icon ?? item.icon },
                set: { store.setIcon(at: path, icon: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.caption)

            if item.type == .button {
                actionEditor(at: path)
            }
        }
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private func actionEditor(at path: [Int]) -> some View {
        let actionType = Binding(
            get: { store.item(at: path)?.selectWorkflow?.actions.first?.type ?? "open-uri" },
            set: { store.setAction(at: path, type: $0, value: "") }
        )

        Picker("Action", selection: actionType) {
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
        .labelsHidden()

        TextField(actionValuePlaceholder(at: path), text: Binding(
            get: { store.item(at: path)?.selectWorkflow?.actions.first?.primaryValue ?? "" },
            set: { value in
                let type = store.item(at: path)?.selectWorkflow?.actions.first?.type ?? "open-uri"
                store.setAction(at: path, type: type, value: value)
            }
        ))
        .textFieldStyle(.roundedBorder)

        let type = store.item(at: path)?.selectWorkflow?.actions.first?.type ?? "open-uri"
        switch type {
        case "execute-command":
            Toggle("Detached", isOn: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.detached ?? true },
                set: { store.setCommandOptions(at: path, detached: $0) }
            ))
            Toggle("Isolated environment", isOn: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.isolated ?? false },
                set: { store.setCommandOptions(at: path, isolated: $0) }
            ))

        case "focus-window":
            TextField("Window title or /regular expression/i", text: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.windowName ?? "" },
                set: { store.setActionWindowName(at: path, value: $0) }
            ))

        case "send-websocket-message":
            TextField("Message", text: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.message ?? "" },
                set: { store.setActionMessage(at: path, value: $0) }
            ))

        case "send-tcp-message":
            TextField("Port", text: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.port.map { String($0) } ?? "" },
                set: { store.setActionPort(at: path, value: $0) }
            ))
            TextField("Message", text: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.message ?? "" },
                set: { store.setActionMessage(at: path, value: $0) }
            ))
            Toggle("Append newline", isOn: Binding(
                get: { store.item(at: path)?.selectWorkflow?.actions.first?.appendNewline ?? false },
                set: { store.setActionNewline(at: path, value: $0) }
            ))

        case "execute-macro":
            Text("Kando stores macros as an ordered JSON array of keyDown/keyUp events. Importing a Kando menu preserves the event data; a visual macro timeline editor is still pending.")
                .font(.caption)
                .foregroundStyle(.secondary)

        default:
            EmptyView()
        }
    }

    private func actionValuePlaceholder(at path: [Int]) -> String {
        switch store.item(at: path)?.selectWorkflow?.actions.first?.type ?? "open-uri" {
        case "open-uri": return "URL"
        case "open-file": return "File or application path"
        case "execute-command": return "Shell command"
        case "execute-macro": return "Macro event data (import existing Kando JSON)"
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
