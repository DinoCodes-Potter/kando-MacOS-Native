import Foundation

/// Mirrors the recursive menu/workflow shape used by Kando's menu-settings v2 format.
/// IDs are local UI identities and are intentionally not written to the interoperable JSON.
struct NativeKandoDocument: Codable {
    var version: String
    var menus: [NativeKandoMenu]
    var collections: [NativeKandoCollection]

    static let empty = NativeKandoDocument(
        version: "3.0.1",
        menus: [],
        collections: [.init(name: "Favorites", icon: "favorite", iconTheme: "material-symbols-rounded", tags: ["favs"])]
    )
}

struct NativeKandoMenu: Codable, Identifiable {
    var id: String { root.name + "|" + shortcut + "|" + shortcutID }
    var root: NativeKandoItem
    var shortcut: String
    var shortcutID: String
    var useFixedPosition: Bool
    var fixedMenuPosition: NativeNormalizedPoint
    var anchored: Bool
    var hoverMode: Bool
    var conditions: NativeMenuConditions?
    var tags: [String]

    enum CodingKeys: String, CodingKey {
        case root, shortcut, shortcutID, useFixedPosition, fixedMenuPosition, anchored, hoverMode, conditions, tags
    }

    init(root: NativeKandoItem, shortcut: String = "", shortcutID: String = "",
         useFixedPosition: Bool = false, fixedMenuPosition: NativeNormalizedPoint = .init(x: 0.5, y: 0.5),
         anchored: Bool = false, hoverMode: Bool = false, conditions: NativeMenuConditions? = nil, tags: [String] = []) {
        self.root = root
        self.shortcut = shortcut
        self.shortcutID = shortcutID
        self.useFixedPosition = useFixedPosition
        self.fixedMenuPosition = fixedMenuPosition
        self.anchored = anchored
        self.hoverMode = hoverMode
        self.conditions = conditions
        self.tags = tags
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        root = try c.decode(NativeKandoItem.self, forKey: .root)
        shortcut = try c.decodeIfPresent(String.self, forKey: .shortcut) ?? ""
        shortcutID = try c.decodeIfPresent(String.self, forKey: .shortcutID) ?? ""
        useFixedPosition = try c.decodeIfPresent(Bool.self, forKey: .useFixedPosition) ?? false
        fixedMenuPosition = try c.decodeIfPresent(NativeNormalizedPoint.self, forKey: .fixedMenuPosition) ?? .init(x: 0.5, y: 0.5)
        anchored = try c.decodeIfPresent(Bool.self, forKey: .anchored) ?? false
        hoverMode = try c.decodeIfPresent(Bool.self, forKey: .hoverMode) ?? false
        conditions = try c.decodeIfPresent(NativeMenuConditions.self, forKey: .conditions)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
    }
}

struct NativeNormalizedPoint: Codable {
    var x: Double
    var y: Double
}

struct NativeMenuConditions: Codable {
    var windowName: String?
    var appName: String?
    var screenArea: NativeScreenArea?
}

struct NativeScreenArea: Codable {
    var xMin: Double?
    var xMax: Double?
    var yMin: Double?
    var yMax: Double?
}

/// Recursive root, button and submenu item. The original type discriminator and
/// workflow property names are retained so native exports can be read by Kando.
struct NativeKandoItem: Codable, Identifiable {
    let id: UUID
    var type: String
    var name: String
    var icon: String
    var iconTheme: String
    var angle: Double?
    var activateWorkflow: NativeWorkflow?
    var scrollUpWorkflow: NativeWorkflow?
    var scrollDownWorkflow: NativeWorkflow?
    var hoverWorkflow: NativeWorkflow?
    var selectWorkflow: NativeWorkflow?
    var openWorkflow: NativeWorkflow?
    var children: [NativeKandoItem]

    enum CodingKeys: String, CodingKey {
        case type, name, icon, iconTheme, angle, activateWorkflow, scrollUpWorkflow
        case scrollDownWorkflow, hoverWorkflow, selectWorkflow, openWorkflow, children
    }

    init(type: String, name: String, icon: String = "", iconTheme: String = "", angle: Double? = nil,
         activateWorkflow: NativeWorkflow? = nil, scrollUpWorkflow: NativeWorkflow? = nil,
         scrollDownWorkflow: NativeWorkflow? = nil, hoverWorkflow: NativeWorkflow? = nil,
         selectWorkflow: NativeWorkflow? = nil, openWorkflow: NativeWorkflow? = nil,
         children: [NativeKandoItem] = []) {
        id = UUID()
        self.type = type
        self.name = name
        self.icon = icon
        self.iconTheme = iconTheme
        self.angle = angle
        self.activateWorkflow = activateWorkflow
        self.scrollUpWorkflow = scrollUpWorkflow
        self.scrollDownWorkflow = scrollDownWorkflow
        self.hoverWorkflow = hoverWorkflow
        self.selectWorkflow = selectWorkflow
        self.openWorkflow = openWorkflow
        self.children = children
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = UUID()
        type = try c.decode(String.self, forKey: .type)
        name = try c.decode(String.self, forKey: .name)
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? ""
        iconTheme = try c.decodeIfPresent(String.self, forKey: .iconTheme) ?? ""
        angle = try c.decodeIfPresent(Double.self, forKey: .angle)
        activateWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .activateWorkflow)
        scrollUpWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .scrollUpWorkflow)
        scrollDownWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .scrollDownWorkflow)
        hoverWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .hoverWorkflow)
        selectWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .selectWorkflow)
        openWorkflow = try c.decodeIfPresent(NativeWorkflow.self, forKey: .openWorkflow)
        children = try c.decodeIfPresent([NativeKandoItem].self, forKey: .children) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        try c.encode(name, forKey: .name)
        try c.encode(icon, forKey: .icon)
        try c.encode(iconTheme, forKey: .iconTheme)
        try c.encodeIfPresent(angle, forKey: .angle)
        try c.encodeIfPresent(activateWorkflow, forKey: .activateWorkflow)
        try c.encodeIfPresent(scrollUpWorkflow, forKey: .scrollUpWorkflow)
        try c.encodeIfPresent(scrollDownWorkflow, forKey: .scrollDownWorkflow)
        try c.encodeIfPresent(hoverWorkflow, forKey: .hoverWorkflow)
        try c.encodeIfPresent(selectWorkflow, forKey: .selectWorkflow)
        try c.encodeIfPresent(openWorkflow, forKey: .openWorkflow)
        if type != "button" { try c.encode(children, forKey: .children) }
    }
}

struct NativeWorkflow: Codable {
    var quickSelectKey: String?
    var actions: [NativeWorkflowAction]
}

struct NativeWorkflowAction: Codable {
    var type: String
    var duration: Double?
    var command: String?
    var detached: Bool?
    var isolated: Bool?
    var macro: [NativeMacroEvent]?
    var appName: String?
    var windowName: String?
    var path: String?
    var menu: String?
    var uri: String?
    var text: String?
    var url: String?
    var message: String?
    var host: String?
    var port: Int?
    var appendNewline: Bool?
    var hotkey: String?
}

struct NativeMacroEvent: Codable {
    var type: String
    var delay: Double?
    var key: String
}

struct NativeKandoCollection: Codable, Identifiable {
    var id: String { name }
    var name: String
    var icon: String
    var iconTheme: String
    var tags: [String]
}
