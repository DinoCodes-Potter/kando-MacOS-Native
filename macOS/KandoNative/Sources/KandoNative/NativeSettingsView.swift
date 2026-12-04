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
            HStack {
                Image(systemName: "circle.grid.3x3.fill").font(.system(size: 22, weight: .semibold)).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kando Native").font(.headline)
                    Text("Menu configuration").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Import…") { store.importMenu() }
                Button("Export…") { store.exportSelectedMenu() }
            }
            .padding(16)

            Divider()

            Form {
                Section("Menu") {
                    HStack {
                        Picker("Selected menu", selection: $store.selectedMenuIndex) {
                            ForEach(Array(store.document.menus.enumerated()), id: \.offset) { index, menu in
                                Text(menu.root.name).tag(index)
                            }
                        }
                        Button {
                            store.addMenu()
                            selectedPath = []
                        } label: { Image(systemName: "plus") }
                        .help("Create a menu")
                    }

                    TextField("Menu name", text: Binding(
                        get: { store.currentMenu?.root.name ?? "" },
                        set: { store.updateRootName($0) }
                    ))
                    TextField("Shortcut", text: Binding(
                        get: { store.currentMenu?.shortcut ?? "" },
                        set: { value in
                            guard store.document.menus.indices.contains(store.selectedMenuIndex) else { return }
                            store.document.menus[store.selectedMenuIndex].shortcut = value
                            store.save()
                        }
                    ))
                    Text("The selected menu shortcut is registered globally. Control-Space is the default; common modifier and key combinations are supported.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("Behaviour and conditions") {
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
                    TextField("Match application (substring or /regex/)", text: Binding(
                        get: { store.currentMenu?.conditions?.appName ?? "" },
                        set: { store.setAppCondition($0) }
                    ))
                    TextField("Match window title (substring or /regex/)", text: Binding(
                        get: { store.currentMenu?.conditions?.windowName ?? "" },
                        set: { store.setWindowCondition($0) }
                    ))
                    Text("Conditions are evaluated when the shortcut is pressed. More-specific matching menus take precedence.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("Cursor screen-area condition") {
                    areaField("X minimum", key: "xMin")
                    areaField("X maximum", key: "xMax")
                    areaField("Y minimum", key: "yMin")
                    areaField("Y maximum", key: "yMax")
                    Text("Coordinates are in macOS screen points relative to the primary display's top-left corner.")
                        .font(.caption).foregroundStyle(.secondary)
                }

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

                Section("Compatibility") {
                    Label("Kando JSON import/export", systemImage: "arrow.left.arrow.right")
                    Text("The native app preserves Kando menu roots, nested submenus and supported select workflows in the versioned JSON format.")
                        .font(.caption).foregroundStyle(.secondary)
                }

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
                        Text("Off").tag("none")
                        ForEach(themeEngine.availableSoundThemes) { theme in
                            Text(theme.name).tag(theme.id)
                        }
                    }
                    Button("Reload themes from Application Support") { themeEngine.reload() }
                    Text("Add JSON theme files to ~/Library/Application Support/KandoNative/themes and sound-theme manifests plus audio files to ~/Library/Application Support/KandoNative/sound-themes.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("Accessibility") {
                    if accessibilityTrusted {
                        Label("Accessibility permission granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Request Accessibility permission") {
                            accessibilityTrusted = MacOSAccessibility.isTrusted(prompt: true)
                        }
                        Text("Required to read the active window title, match window conditions, focus a particular window and simulate certain input actions.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .padding(.horizontal, 8)

            Divider()
            HStack {
                Text(store.statusMessage.isEmpty ? "Settings are saved automatically." : store.statusMessage)
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Save") { store.save() }
            }
            .padding(12)
        }
        .frame(minWidth: 600, minHeight: 620)
        .onChange(of: store.selectedMenuIndex) { _ in selectedPath = [] }
        .onAppear { accessibilityTrusted = MacOSAccessibility.isTrusted() }
    }

    @ViewBuilder
    private func itemEditor(_ item: KandoMenuItem, at path: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: Self.symbol(for: item.icon)).frame(width: 22).foregroundStyle(.secondary)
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

            TextField("Icon (SF Symbol name)", text: Binding(
                get: { store.item(at: path)?.icon ?? item.icon },
                set: { store.setIcon(at: path, icon: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.caption)

            if item.type == .button {
                let action = item.selectWorkflow?.actions.first
                Picker("Action", selection: Binding(
                    get: { action?.type ?? "open-uri" },
                    set: { store.setAction(at: path, type: $0, value: "") }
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
                .labelsHidden()

                TextField("Action value (URL, path, command, text, menu name, or key)", text: Binding(
                    get: { store.item(at: path)?.selectWorkflow?.actions.first?.primaryValue ?? "" },
                    set: { value in
                        let type = store.item(at: path)?.selectWorkflow?.actions.first?.type ?? "open-uri"
                        store.setAction(at: path, type: type, value: value)
                    }
                ))
                .textFieldStyle(.roundedBorder)

                if action?.type == "send-websocket-message" {
                    TextField("Message", text: Binding(
                        get: { store.item(at: path)?.selectWorkflow?.actions.first?.message ?? "" },
                        set: { store.setActionMessage(at: path, value: $0) }
                    ))
                }

                if action?.type == "send-tcp-message" {
                    TextField("Port", text: Binding(
                        get: { store.item(at: path)?.selectWorkflow?.actions.first?.port.map(String.init) ?? "23" },
                        set: { store.setActionPort(at: path, value: $0) }
                    ))
                    Toggle("Append CRLF newline", isOn: Binding(
                        get: { store.item(at: path)?.selectWorkflow?.actions.first?.appendNewline ?? false },
                        set: { store.setActionNewline(at: path, value: $0) }
                    ))
                }

                if action?.type == "execute-command" {
                    Toggle("Detached process", isOn: Binding(
                        get: { store.item(at: path)?.selectWorkflow?.actions.first?.detached ?? true },
                        set: { store.setCommandOptions(at: path, detached: $0) }
                    ))
                    Toggle("Isolated environment", isOn: Binding(
                        get: { store.item(at: path)?.selectWorkflow?.actions.first?.isolated ?? false },
                        set: { store.setCommandOptions(at: path, isolated: $0) }
                    ))
                }

                if action?.type == "execute-macro" {
                    Text("Macro events are stored in Kando's JSON event format. Import a Kando menu containing a macro to preserve its event sequence.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private func areaField(_ title: String, key: String) -> some View {
        TextField(title, text: Binding(
            get: {
                let area = store.currentMenu?.conditions?.screenArea
                let value: Double?
                switch key {
                case "xMin": value = area?.xMin
                case "xMax": value = area?.xMax
                case "yMin": value = area?.yMin
                default: value = area?.yMax
                }
                return value.map { String($0) } ?? ""
            },
            set: { store.setScreenAreaCoordinate(key, value: $0) }
        ))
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
