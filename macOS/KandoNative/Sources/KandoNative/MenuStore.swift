import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

@MainActor
final class MenuStore: ObservableObject {
    static let shared = MenuStore()

    @Published var document: KandoDocument
    @Published var selectedMenuIndex = 0
    @Published var statusMessage = ""
    var onShortcutChange: (() -> Void)?

    private let fileManager = FileManager.default
    private let configURL: URL

    private init() {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let kandoDirectory = support.appendingPathComponent("kando", isDirectory: true)
        let nativeDirectory = support.appendingPathComponent("KandoNative", isDirectory: true)
        let kandoMenus = kandoDirectory.appendingPathComponent("menus.json")
        let nativeMenus = nativeDirectory.appendingPathComponent("menus.json")

        // Prefer the real Kando v3 configuration so the native port opens the user's
        // existing menus instead of silently starting with a separate empty profile.
        // Keep compatibility with earlier experimental native builds as a fallback.
        if fileManager.fileExists(atPath: kandoMenus.path) {
            configURL = kandoMenus
        } else if fileManager.fileExists(atPath: nativeMenus.path) {
            configURL = nativeMenus
        } else {
            configURL = kandoMenus
        }

        document = Self.exampleDocument()
        load()
    }

    var currentMenu: KandoMenu? {
        guard document.menus.indices.contains(selectedMenuIndex) else { return nil }
        return document.menus[selectedMenuIndex]
    }

    private var shortcutInhibitionCount = 0
    @Published private(set) var shortcutsManuallyDisabled = false
    var shortcutsInhibited: Bool { shortcutInhibitionCount > 0 || shortcutsManuallyDisabled }

    /// Returns matching menus ordered from the most to least specific condition set.
    /// Unconditional menus remain valid fallbacks when no conditional menu matches.
    func matchingMenuIndexes(in candidates: [Int], context: NativeWindowContext) -> [Int] {
        let matching = candidates.filter { index in
            guard document.menus.indices.contains(index) else { return false }
            return MacOSAccessibility.matches(document.menus[index].conditions, context: context)
        }
        return matching.sorted { lhs, rhs in
            let left = MacOSAccessibility.specificity(document.menus[lhs].conditions)
            let right = MacOSAccessibility.specificity(document.menus[rhs].conditions)
            return left == right ? lhs < rhs : left > right
        }
    }

    func beginShortcutInhibition() {
        shortcutInhibitionCount += 1
        onShortcutChange?()
    }

    func endShortcutInhibition() {
        shortcutInhibitionCount = max(0, shortcutInhibitionCount - 1)
        onShortcutChange?()
    }

    func toggleManualShortcutInhibition() {
        shortcutsManuallyDisabled.toggle()
        onShortcutChange?()
    }

    private static func exampleDocument() -> KandoDocument {
        let children = [
            KandoMenuItem(type: .button, name: "Browser", icon: "globe", selectWorkflow: .init(actions: [.init(type: "open-uri", value: "https://www.google.com")])),
            KandoMenuItem(type: .button, name: "Finder", icon: "folder", selectWorkflow: .init(actions: [.init(type: "open-file", value: "/System/Library/CoreServices/Finder.app")])),
            KandoMenuItem(type: .button, name: "Terminal", icon: "terminal", selectWorkflow: .init(actions: [.init(type: "open-file", value: "/System/Applications/Utilities/Terminal.app")])),
            KandoMenuItem(type: .button, name: "Music", icon: "music.note", selectWorkflow: .init(actions: [.init(type: "open-file", value: "/System/Applications/Music.app")])),
            KandoMenuItem(type: .submenu, name: "More", icon: "ellipsis", children: [
                KandoMenuItem(type: .button, name: "System Settings", icon: "gearshape", selectWorkflow: .init(actions: [.init(type: "open-file", value: "/System/Applications/System Settings.app")])),
                KandoMenuItem(type: .button, name: "Copy greeting", icon: "doc.on.doc", selectWorkflow: .init(actions: [.init(type: "set-clipboard", value: "Hello from Kando Native")])),
                KandoMenuItem(type: .button, name: "Open project site", icon: "link", selectWorkflow: .init(actions: [.init(type: "open-uri", value: "https://kando.menu")]))
            ]),
            KandoMenuItem(type: .button, name: "Mail", icon: "envelope", selectWorkflow: .init(actions: [.init(type: "open-file", value: "/System/Applications/Mail.app")]))
        ]
        let root = KandoMenuItem(type: .root, name: "Kando", icon: "circle.grid.3x3.fill", children: children)
        return KandoDocument(menus: [KandoMenu(root: root, shortcut: "Control+Space")])
    }

    private func load() {
        guard let data = try? Data(contentsOf: configURL) else { return }
        do {
            let decoder = JSONDecoder()
            if let document = try? decoder.decode(KandoDocument.self, from: data), !document.menus.isEmpty {
                self.document = document
            } else if let exported = try? decoder.decode(KandoExport.self, from: data) {
                self.document = KandoDocument(menus: [exported.menu])
            }
            selectedMenuIndex = min(selectedMenuIndex, max(0, document.menus.count - 1))
        }
    }

    func save() {
        do {
            try fileManager.createDirectory(at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(document)
            try data.write(to: configURL, options: .atomic)
            statusMessage = "Saved to Application Support."
            onShortcutChange?()
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }

    func importKandoFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            if let document = try? decoder.decode(KandoDocument.self, from: data), !document.menus.isEmpty {
                self.document = document
            } else if let exported = try? decoder.decode(KandoExport.self, from: data) {
                self.document = KandoDocument(menus: [exported.menu])
            } else {
                throw NSError(domain: "KandoNative", code: 1, userInfo: [NSLocalizedDescriptionKey: "This file is not a recognized Kando menu export or settings file."])
            }
            selectedMenuIndex = 0
            save()
            statusMessage = "Imported Kando menu data."
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    func exportSelectedMenu() {
        guard let menu = currentMenu else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Kando-Menu.json"
        panel.title = "Export Kando Menu"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try JSONEncoder.pretty.encode(KandoExport(menu: menu))
            try data.write(to: url, options: .atomic)
            statusMessage = "Exported Kando-compatible menu."
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    func importMenu() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.title = "Import Kando Menu"
        if panel.runModal() == .OK, let url = panel.url { importKandoFile(url) }
    }

    func updateRootName(_ name: String) {
        guard document.menus.indices.contains(selectedMenuIndex) else { return }
        document.menus[selectedMenuIndex].root.name = name
        save()
    }

    func updateCurrentMenu(_ update: (inout KandoMenu) -> Void) {
        guard document.menus.indices.contains(selectedMenuIndex) else { return }
        update(&document.menus[selectedMenuIndex])
        save()
    }

    func setAppCondition(_ value: String) {
        updateCurrentMenu { menu in
            let app = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value
            let window = menu.conditions?.windowName
            let area = menu.conditions?.screenArea
            menu.conditions = (app == nil && window == nil && area == nil)
                ? nil
                : KandoMenuConditions(windowName: window, appName: app, screenArea: area)
        }
    }

    func setWindowCondition(_ value: String) {
        updateCurrentMenu { menu in
            let window = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value
            let app = menu.conditions?.appName
            let area = menu.conditions?.screenArea
            menu.conditions = (app == nil && window == nil && area == nil)
                ? nil
                : KandoMenuConditions(windowName: window, appName: app, screenArea: area)
        }
    }

    func setScreenAreaCoordinate(_ coordinate: String, value: String) {
        updateCurrentMenu { menu in
            var area = menu.conditions?.screenArea ?? KandoScreenArea(
                xMin: nil, xMax: nil, yMin: nil, yMax: nil
            )
            let number = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : Double(value)
            switch coordinate {
            case "xMin": area.xMin = number
            case "xMax": area.xMax = number
            case "yMin": area.yMin = number
            case "yMax": area.yMax = number
            default: return
            }
            let app = menu.conditions?.appName
            let window = menu.conditions?.windowName
            let hasArea = area.xMin != nil || area.xMax != nil || area.yMin != nil || area.yMax != nil
            menu.conditions = (!hasArea && app == nil && window == nil)
                ? nil
                : KandoMenuConditions(windowName: window, appName: app, screenArea: hasArea ? area : nil)
        }
    }

    func children(at path: [Int]) -> [KandoMenuItem] {
        guard let root = currentMenu?.root else { return [] }
        var node = root
        for index in path {
            guard let children = node.children, children.indices.contains(index) else { return [] }
            node = children[index]
        }
        return node.children ?? []
    }

    func item(at path: [Int]) -> KandoMenuItem? {
        guard !path.isEmpty, let root = currentMenu?.root else { return nil }
        var node = root
        for index in path {
            guard let children = node.children, children.indices.contains(index) else { return nil }
            node = children[index]
        }
        return node
    }

    func itemOrRoot(at path: [Int]) -> KandoMenuItem? {
        path.isEmpty ? currentMenu?.root : item(at: path)
    }

    func workflow(at path: [Int], slot: KandoWorkflowSlot) -> KandoWorkflow? {
        guard let item = itemOrRoot(at: path) else { return nil }
        return slot.value(from: item)
    }

    func addWorkflowAction(at path: [Int], slot: KandoWorkflowSlot) {
        updateMenuItem(at: path) { item in
            var workflow = slot.value(from: item) ?? KandoWorkflow(actions: [])
            workflow.actions.append(KandoAction(type: "open-uri"))
            slot.set(workflow, on: &item)
        }
    }

    func removeWorkflowAction(at path: [Int], slot: KandoWorkflowSlot, index: Int) {
        updateMenuItem(at: path) { item in
            guard var workflow = slot.value(from: item), workflow.actions.indices.contains(index) else { return }
            workflow.actions.remove(at: index)
            slot.set(workflow, on: &item)
        }
    }

    func setWorkflowAction(
        at path: [Int],
        slot: KandoWorkflowSlot,
        index: Int,
        type: String,
        value: String
    ) {
        updateMenuItem(at: path) { item in
            var workflow = slot.value(from: item) ?? KandoWorkflow(actions: [])
            if workflow.actions.indices.contains(index) {
                if workflow.actions[index].type == type {
                    workflow.actions[index].setPrimaryValue(value)
                } else {
                    workflow.actions[index] = KandoAction(type: type, value: value)
                }
            } else if index == workflow.actions.count {
                workflow.actions.append(KandoAction(type: type, value: value))
            } else {
                return
            }
            slot.set(workflow, on: &item)
        }
    }

    func updateWorkflowAction(
        at path: [Int],
        slot: KandoWorkflowSlot,
        index: Int,
        update: (inout KandoAction) -> Void
    ) {
        updateMenuItem(at: path) { item in
            var workflow = slot.value(from: item) ?? KandoWorkflow(actions: [])
            guard workflow.actions.indices.contains(index) else { return }
            update(&workflow.actions[index])
            slot.set(workflow, on: &item)
        }
    }

    private func updateMenuItem(at path: [Int], transform: (inout KandoMenuItem) -> Void) {
        if path.isEmpty {
            guard document.menus.indices.contains(selectedMenuIndex) else { return }
            transform(&document.menus[selectedMenuIndex].root)
            save()
        } else {
            updateItem(at: path, transform: transform)
        }
    }

    func renameItem(at path: [Int], name: String) {
        updateItem(at: path) { $0.name = name }
    }

    func setIcon(at path: [Int], icon: String) {
        updateItem(at: path) { $0.icon = icon }
    }

    func setItemAngle(at path: [Int], value: String) {
        updateMenuItem(at: path) { item in
            item.angle = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : Double(value)
        }
    }

    func setWorkflowQuickSelect(at path: [Int], slot: KandoWorkflowSlot, value: String) {
        updateMenuItem(at: path) { item in
            var workflow = slot.value(from: item) ?? KandoWorkflow(actions: [])
            workflow.quickSelectKey = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : value
            slot.set(workflow, on: &item)
        }
    }

    func addWorkflowAction(at path: [Int]) {
        updateItem(at: path) { item in
            var workflow = item.selectWorkflow ?? KandoWorkflow(actions: [])
            workflow.actions.append(KandoAction(type: "open-uri"))
            item.selectWorkflow = workflow
        }
    }

    func removeWorkflowAction(at path: [Int], index: Int) {
        updateItem(at: path) { item in
            guard var workflow = item.selectWorkflow,
                  workflow.actions.indices.contains(index) else { return }
            workflow.actions.remove(at: index)
            item.selectWorkflow = workflow
        }
    }

    func setAction(at path: [Int], type: String, value: String, index: Int = 0) {
        updateItem(at: path) { item in
            var workflow = item.selectWorkflow ?? KandoWorkflow(actions: [])
            if workflow.actions.indices.contains(index) {
                if workflow.actions[index].type == type {
                    workflow.actions[index].setPrimaryValue(value)
                } else {
                    workflow.actions[index] = KandoAction(type: type, value: value)
                }
            } else if index == workflow.actions.count {
                workflow.actions.append(KandoAction(type: type, value: value))
            }
            item.selectWorkflow = workflow
        }
    }

    func updateSelectAction(
        at path: [Int],
        index: Int = 0,
        update: (inout KandoAction) -> Void
    ) {
        updateItem(at: path) { item in
            var workflow = item.selectWorkflow ?? KandoWorkflow(actions: [])
            var action = workflow.actions.indices.contains(index)
                ? workflow.actions[index]
                : KandoAction(type: "open-uri")
            update(&action)
            if workflow.actions.indices.contains(index) {
                workflow.actions[index] = action
            } else if index == workflow.actions.count {
                workflow.actions.append(action)
            }
            item.selectWorkflow = workflow
        }
    }

    func setActionMessage(at path: [Int], value: String, index: Int = 0) {
        updateSelectAction(at: path, index: index) { action in action.message = value }
    }

    func setActionAppName(at path: [Int], value: String, index: Int = 0) {
        updateSelectAction(at: path, index: index) { action in
            action.appName = value.isEmpty ? nil : value
        }
    }

    func setActionWindowName(at path: [Int], value: String, index: Int = 0) {
        updateSelectAction(at: path, index: index) { action in
            action.windowName = value.isEmpty ? nil : value
        }
    }

    func setActionPort(at path: [Int], value: String, index: Int = 0) {
        updateSelectAction(at: path, index: index) { action in action.port = Int(value) }
    }

    func setActionNewline(at path: [Int], value: Bool, index: Int = 0) {
        updateSelectAction(at: path, index: index) { action in action.appendNewline = value }
    }

    func setCommandOptions(
        at path: [Int],
        index: Int = 0,
        detached: Bool? = nil,
        isolated: Bool? = nil
    ) {
        updateSelectAction(at: path, index: index) { action in
            if let detached { action.detached = detached }
            if let isolated { action.isolated = isolated }
        }
    }

    func setMacroJSON(at path: [Int], value: String, index: Int = 0) {
        guard let data = value.data(using: .utf8),
              let events = try? JSONDecoder().decode([KandoMacroEvent].self, from: data) else {
            statusMessage = "Macro must be a JSON array of { type, key, delay? } events."
            return
        }
        updateSelectAction(at: path, index: index) { action in action.macro = events }
    }

    func addItem(to path: [Int], submenu: Bool) {
        let item: KandoMenuItem
        if submenu {
            item = KandoMenuItem(type: .submenu, name: "New Submenu", icon: "folder", children: [])
        } else {
            item = KandoMenuItem(type: .button, name: "New Item", icon: "app", selectWorkflow: .init(actions: [.init(type: "open-uri", value: "https://")]))
        }
        updateChildren(of: path) { $0.append(item) }
    }

    func deleteItem(at path: [Int]) {
        guard let index = path.last else { return }
        updateChildren(of: Array(path.dropLast())) { children in
            if children.indices.contains(index) { children.remove(at: index) }
        }
    }

    func addMenu() {
        let root = KandoMenuItem(type: .root, name: "New Menu", icon: "circle.grid.3x3.fill", children: [])
        document.menus.append(KandoMenu(root: root))
        selectedMenuIndex = document.menus.count - 1
        save()
    }

    private func updateItem(at path: [Int], transform: (inout KandoMenuItem) -> Void) {
        guard let index = path.first, document.menus.indices.contains(selectedMenuIndex) else { return }
        func mutate(_ item: inout KandoMenuItem, remaining: ArraySlice<Int>) {
            guard let next = remaining.first else { transform(&item); return }
            guard var children = item.children, children.indices.contains(next) else { return }
            mutate(&children[next], remaining: remaining.dropFirst())
            item.children = children
        }
        var root = document.menus[selectedMenuIndex].root
        var children = root.children ?? []
        guard children.indices.contains(index) else { return }
        mutate(&children[index], remaining: path.dropFirst())
        root.children = children
        document.menus[selectedMenuIndex].root = root
        save()
    }

    private func updateChildren(of path: [Int], transform: (inout [KandoMenuItem]) -> Void) {
        guard document.menus.indices.contains(selectedMenuIndex) else { return }
        if path.isEmpty {
            var root = document.menus[selectedMenuIndex].root
            var children = root.children ?? []
            transform(&children)
            root.children = children
            document.menus[selectedMenuIndex].root = root
        } else {
            updateItemWithoutSaving(at: path) { item in
                var children = item.children ?? []
                transform(&children)
                item.children = children
            }
        }
        save()
    }

    private func updateItemWithoutSaving(at path: [Int], transform: (inout KandoMenuItem) -> Void) {
        guard let first = path.first, document.menus.indices.contains(selectedMenuIndex) else { return }
        func mutate(_ item: inout KandoMenuItem, remaining: ArraySlice<Int>) {
            guard let next = remaining.first else { transform(&item); return }
            guard var children = item.children, children.indices.contains(next) else { return }
            mutate(&children[next], remaining: remaining.dropFirst())
            item.children = children
        }
        var root = document.menus[selectedMenuIndex].root
        var children = root.children ?? []
        guard children.indices.contains(first) else { return }
        mutate(&children[first], remaining: path.dropFirst())
        root.children = children
        document.menus[selectedMenuIndex].root = root
    }
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
