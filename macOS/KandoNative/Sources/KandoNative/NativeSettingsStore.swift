import Combine
import Foundation

@MainActor
final class NativeSettingsStore: ObservableObject {
    @Published private(set) var document: NativeKandoDocument
    @Published private(set) var lastError: String?

    private let fileURL: URL
    private let encoder: JSONEncoder

    init(fileManager: FileManager = .default) {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("KandoNative", isDirectory: true)
        fileURL = directory.appendingPathComponent("menu-settings-v2.json")

        let jsonEncoder = JSONEncoder()
        jsonEncoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder = jsonEncoder

        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: fileURL.path) {
                document = try JSONDecoder().decode(NativeKandoDocument.self, from: Data(contentsOf: fileURL))
            } else {
                document = Self.exampleDocument
                try save()
            }
        } catch {
            document = Self.exampleDocument
            lastError = "Could not load settings: \(error.localizedDescription)"
        }
    }

    func replaceDocument(with newDocument: NativeKandoDocument) {
        document = newDocument
        do { try save() }
        catch { lastError = "Could not save settings: \(error.localizedDescription)" }
    }

    func importDocument(from url: URL) throws {
        let imported = try JSONDecoder().decode(NativeKandoDocument.self, from: Data(contentsOf: url))
        document = imported
        try save()
    }

    func exportDocument(to url: URL) throws {
        try encoder.encode(document).write(to: url, options: .atomic)
    }

    func save() throws {
        try encoder.encode(document).write(to: fileURL, options: .atomic)
        lastError = nil
    }

    private static var exampleDocument: NativeKandoDocument {
        let website = NativeWorkflow(actions: [
            NativeWorkflowAction(type: "open-uri", uri: "https://kando.menu")
        ])
        let finder = NativeWorkflow(actions: [
            NativeWorkflowAction(type: "execute-command", command: "open -a Finder", detached: true)
        ])
        let settings = NativeWorkflow(actions: [
            NativeWorkflowAction(type: "execute-command", command: "open -a 'System Settings'", detached: true)
        ])

        let root = NativeKandoItem(
            type: "root",
            name: "Example Menu",
            icon: "apps",
            iconTheme: "material-symbols-rounded",
            children: [
                NativeKandoItem(type: "button", name: "Kando Website", icon: "language",
                                iconTheme: "material-symbols-rounded", selectWorkflow: website),
                NativeKandoItem(type: "button", name: "Finder", icon: "folder",
                                iconTheme: "material-symbols-rounded", selectWorkflow: finder),
                NativeKandoItem(type: "submenu", name: "More", icon: "more_horiz",
                                iconTheme: "material-symbols-rounded", children: [
                    NativeKandoItem(type: "button", name: "System Settings", icon: "settings",
                                    iconTheme: "material-symbols-rounded", selectWorkflow: settings)
                ])
            ]
        )

        return NativeKandoDocument(
            version: "3.0.1",
            menus: [NativeKandoMenu(root: root, shortcut: "Control+Space")],
            collections: [.init(name: "Favorites", icon: "favorite",
                                iconTheme: "material-symbols-rounded", tags: ["favs"])]
        )
    }
}
