import Foundation

enum MenuAction: String, Codable { case openURL, launchApplication }

struct MenuItem: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var symbol: String
    var action: MenuAction
    var target: String

    static let examples: [MenuItem] = [
        .init(id: "browser", title: "Browser", symbol: "globe", action: .openURL, target: "https://www.google.com"),
        .init(id: "files", title: "Files", symbol: "folder", action: .launchApplication, target: "/System/Library/CoreServices/Finder.app"),
        .init(id: "terminal", title: "Terminal", symbol: "terminal", action: .launchApplication, target: "/System/Applications/Utilities/Terminal.app"),
        .init(id: "music", title: "Music", symbol: "music.note", action: .launchApplication, target: "/System/Applications/Music.app"),
        .init(id: "settings", title: "Settings", symbol: "gearshape", action: .launchApplication, target: "/System/Applications/System Settings.app"),
        .init(id: "mail", title: "Mail", symbol: "envelope", action: .launchApplication, target: "/System/Applications/Mail.app")
    ]
}
