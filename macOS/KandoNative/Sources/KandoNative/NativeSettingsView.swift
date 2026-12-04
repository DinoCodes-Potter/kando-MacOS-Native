import AppKit
import SwiftUI

@MainActor
struct NativeSettingsView: View {
    @ObservedObject private var store = MenuStore.shared
    @State private var selectedPath: [Int] = []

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
                    Text("Open file / app").tag("open-file")
                    Text("Run command").tag("execute-command")
                    Text("Copy text").tag("set-clipboard")
                    Text("Open another menu").tag("open-menu")
                    Text("Simulate hotkey").tag("simulate-hotkey")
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
            }
        }
        .padding(.vertical, 5)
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
