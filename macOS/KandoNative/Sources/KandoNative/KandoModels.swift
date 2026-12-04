import Foundation

enum KandoItemType: String, Codable {
    case root
    case button
    case submenu
}

struct KandoAction: Codable, Hashable {
    var type: String
    var uri: String?
    var path: String?
    var command: String?
    var text: String?
    var duration: Double?

    init(type: String, value: String = "") {
        self.type = type
        switch type {
        case "open-uri": uri = value
        case "open-file": path = value
        case "execute-command": command = value
        case "set-clipboard": text = value
        default: break
        }
    }

    var primaryValue: String {
        switch type {
        case "open-uri": return uri ?? ""
        case "open-file": return path ?? ""
        case "execute-command": return command ?? ""
        case "set-clipboard": return text ?? ""
        default: return ""
        }
    }

    mutating func setPrimaryValue(_ value: String) {
        switch type {
        case "open-uri": uri = value
        case "open-file": path = value
        case "execute-command": command = value
        case "set-clipboard": text = value
        default: break
        }
    }
}

struct KandoWorkflow: Codable, Hashable {
    var quickSelectKey: String?
    var actions: [KandoAction]

    init(actions: [KandoAction] = []) {
        self.actions = actions
    }

    private enum CodingKeys: String, CodingKey { case quickSelectKey, actions }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        quickSelectKey = try values.decodeIfPresent(String.self, forKey: .quickSelectKey)
        actions = try values.decodeIfPresent([KandoAction].self, forKey: .actions) ?? []
    }
}

struct KandoMenuItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var type: KandoItemType
    var name: String
    var icon: String
    var iconTheme: String
    var angle: Double?
    var children: [KandoMenuItem]?
    var selectWorkflow: KandoWorkflow?
    var activateWorkflow: KandoWorkflow?
    var openWorkflow: KandoWorkflow?
    var hoverWorkflow: KandoWorkflow?

    init(
        type: KandoItemType,
        name: String,
        icon: String,
        children: [KandoMenuItem]? = nil,
        selectWorkflow: KandoWorkflow? = nil
    ) {
        self.type = type
        self.name = name
        self.icon = icon
        self.iconTheme = "kando"
        self.children = children
        self.selectWorkflow = selectWorkflow
    }

    private enum CodingKeys: String, CodingKey {
        case type, name, icon, iconTheme, angle, children
        case selectWorkflow, activateWorkflow, openWorkflow, hoverWorkflow
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = UUID()
        type = try values.decode(KandoItemType.self, forKey: .type)
        name = try values.decode(String.self, forKey: .name)
        icon = try values.decodeIfPresent(String.self, forKey: .icon) ?? "circle"
        iconTheme = try values.decodeIfPresent(String.self, forKey: .iconTheme) ?? "kando"
        angle = try values.decodeIfPresent(Double.self, forKey: .angle)
        children = try values.decodeIfPresent([KandoMenuItem].self, forKey: .children)
        selectWorkflow = try values.decodeIfPresent(KandoWorkflow.self, forKey: .selectWorkflow)
        activateWorkflow = try values.decodeIfPresent(KandoWorkflow.self, forKey: .activateWorkflow)
        openWorkflow = try values.decodeIfPresent(KandoWorkflow.self, forKey: .openWorkflow)
        hoverWorkflow = try values.decodeIfPresent(KandoWorkflow.self, forKey: .hoverWorkflow)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(type, forKey: .type)
        try values.encode(name, forKey: .name)
        try values.encode(icon, forKey: .icon)
        try values.encode(iconTheme, forKey: .iconTheme)
        try values.encodeIfPresent(angle, forKey: .angle)
        try values.encodeIfPresent(children, forKey: .children)
        try values.encodeIfPresent(selectWorkflow, forKey: .selectWorkflow)
        try values.encodeIfPresent(activateWorkflow, forKey: .activateWorkflow)
        try values.encodeIfPresent(openWorkflow, forKey: .openWorkflow)
        try values.encodeIfPresent(hoverWorkflow, forKey: .hoverWorkflow)
    }
}

struct KandoMenu: Codable, Hashable {
    var root: KandoMenuItem
    var shortcut: String = ""
    var shortcutID: String = ""
    var useFixedPosition: Bool = false
    var fixedMenuPosition: MenuPosition = .init(x: 0.5, y: 0.5)
    var anchored: Bool = false
    var hoverMode: Bool = false
    var tags: [String] = []

    private enum CodingKeys: String, CodingKey {
        case root, shortcut, shortcutID, useFixedPosition, fixedMenuPosition, anchored, hoverMode, tags
    }

    init(root: KandoMenuItem, shortcut: String = "") {
        self.root = root
        self.shortcut = shortcut
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        root = try values.decode(KandoMenuItem.self, forKey: .root)
        shortcut = try values.decodeIfPresent(String.self, forKey: .shortcut) ?? ""
        shortcutID = try values.decodeIfPresent(String.self, forKey: .shortcutID) ?? ""
        useFixedPosition = try values.decodeIfPresent(Bool.self, forKey: .useFixedPosition) ?? false
        fixedMenuPosition = try values.decodeIfPresent(MenuPosition.self, forKey: .fixedMenuPosition) ?? .init(x: 0.5, y: 0.5)
        anchored = try values.decodeIfPresent(Bool.self, forKey: .anchored) ?? false
        hoverMode = try values.decodeIfPresent(Bool.self, forKey: .hoverMode) ?? false
        tags = try values.decodeIfPresent([String].self, forKey: .tags) ?? []
    }
}

struct MenuPosition: Codable, Hashable {
    var x: Double
    var y: Double
}

struct KandoCollection: Codable, Hashable {
    var name: String
    var icon: String
    var iconTheme: String
    var tags: [String]
}

struct KandoDocument: Codable {
    var version: String = "3.0.1"
    var menus: [KandoMenu]
    var collections: [KandoCollection] = []

    private enum CodingKeys: String, CodingKey { case version, menus, collections }

    init(menus: [KandoMenu], version: String = "3.0.1", collections: [KandoCollection] = []) {
        self.version = version
        self.menus = menus
        self.collections = collections
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(String.self, forKey: .version) ?? "3.0.1"
        menus = try values.decodeIfPresent([KandoMenu].self, forKey: .menus) ?? []
        collections = try values.decodeIfPresent([KandoCollection].self, forKey: .collections) ?? []
    }
}

struct KandoExport: Codable {
    var version: String = "3.0.1"
    var menu: KandoMenu
}
