import SwiftUI

struct NativeSettingsView: View {
    @ObservedObject private var store = MenuStore.shared
    @State private var selectedPath: [Int] = []

    private var currentChildren: [KandoMenuItem] { store.children(at: selectedPath) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "circle.grid.3x3.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.tint)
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
                        } label: {
                            Image(systemName: "plus")
                        }
                        .help("Create a menu")
                    }

                    if let menu = store.currentMenu {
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
                        Text("Kando shortcut strings are preserved on import/export. The native build currently binds Control-Space globally.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(selectedPath.isEmpty ? "Top-level items" : "Submenu items") {
                    if !selectedPath.isEmpty {
                        Button {
                            selectedPath.removeLast()
                        } label: {
                            Label("Back to parent menu", systemImage: "arrow.turn.up.left")
                        }
                    }

                    if currentChildren.isEmpty {
                        ContentUnavailableView("No items yet", systemImage: "circle.grid.2x2", description: Text("Add an item or submenu below."))
                            .frame(maxWidth: .infinity)
                    }

                    ForEach(Array(currentChildren.enumerated()), id: \.element.id) { index, item in
                        itemEditor(item, at: selectedPath + [index])
                    }

                    HStack {
                        Button {
                            store.addItem(to: selectedPath, submenu: false)
                        } label: {
                            Label("Add item", systemImage: "plus")
                        }
                        Button {
                            store.addItem(to: selectedPath, submenu: true)
                        } label: {
                            Label("Add submenu", systemImage: "folder.badge.plus")
                        }
                    }
                }

                Section("Compatibility") {
                    Label("Kando JSON import/export", systemImage: "arrow.left.arrow.right")
                    Text("The native app reads and writes Kando's versioned menu structure, including nested submenus and supported select workflows.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
        .frame(minWidth: 600, minHeight: 620)
        .onChange(of: store.selectedMenuIndex) { _ in selectedPath = [] }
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
                Button(role: .destructive) {
                    store.deleteItem(at: path)
                } label: {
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
                }
                .labelsHidden()

                TextField("Action value", text: Binding(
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
        let known: [String: String] = [
            "internet": "globe", "web": "globe", "folder": "folder",
            "terminal": "terminal", "music": "music.note", "settings": "gearshape",
            "mail": "envelope", "close-menu-item": "xmark", "home": "house"
        ]
        return known[leaf] ?? (NSImage(systemSymbolName: leaf, accessibilityDescription: nil) == nil ? "app" : leaf)
    }
}
