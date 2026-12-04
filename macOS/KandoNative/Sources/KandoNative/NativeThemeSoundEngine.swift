import AppKit
import Combine
import Foundation
import SwiftUI

struct NativeMenuTheme: Codable, Identifiable {
    var id: String
    var name: String
    var background: String
    var center: String
    var wedge: String
    var selectedWedge: String
    var separator: String
    var text: String
    var selectedText: String

    static let system = NativeMenuTheme(
        id: "system",
        name: "macOS System",
        background: "#202124B8",
        center: "#FFFFFF22",
        wedge: "#FFFFFF12",
        selectedWedge: "#0A84FFFF",
        separator: "#FFFFFF33",
        text: "#F5F5F7FF",
        selectedText: "#FFFFFFFF"
    )
}

struct NativeSoundTheme: Codable, Identifiable {
    var id: String
    var name: String
    /// Event names such as hover, select, submenu, open, close and back map to bundled sound files.
    var sounds: [String: String]
}

@MainActor
final class NativeThemeSoundEngine: ObservableObject {
    static let shared = NativeThemeSoundEngine()

    @Published private(set) var theme: NativeMenuTheme = .system
    @Published private(set) var soundTheme: NativeSoundTheme?
    @Published private(set) var availableThemes: [NativeMenuTheme] = [.system]
    @Published private(set) var availableSoundThemes: [NativeSoundTheme] = []

    private let root: URL
    private var soundCache: [String: NSSound] = [:]

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        root = support.appendingPathComponent("KandoNative", isDirectory: true)
        reload()
    }

    func reload() {
        let themesDirectory = root.appendingPathComponent("themes", isDirectory: true)
        let soundsDirectory = root.appendingPathComponent("sound-themes", isDirectory: true)
        try? FileManager.default.createDirectory(at: themesDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: soundsDirectory, withIntermediateDirectories: true)

        availableThemes = [.system] + loadFiles(in: themesDirectory, as: NativeMenuTheme.self)
        availableSoundThemes = loadFiles(in: soundsDirectory, as: NativeSoundTheme.self)
        let savedTheme = UserDefaults.standard.string(forKey: "KandoNative.menuTheme") ?? "system"
        theme = availableThemes.first(where: { $0.id == savedTheme }) ?? .system
        let savedSound = UserDefaults.standard.string(forKey: "KandoNative.soundTheme")
        soundTheme = availableSoundThemes.first(where: { $0.id == savedSound })
        soundCache.removeAll()
    }

    func selectTheme(_ id: String) {
        theme = availableThemes.first(where: { $0.id == id }) ?? .system
        UserDefaults.standard.set(theme.id, forKey: "KandoNative.menuTheme")
    }

    func selectSoundTheme(_ id: String?) {
        guard let id, id != "none" else {
            soundTheme = nil
            UserDefaults.standard.removeObject(forKey: "KandoNative.soundTheme")
            return
        }
        soundTheme = availableSoundThemes.first(where: { $0.id == id })
        UserDefaults.standard.set(soundTheme?.id, forKey: "KandoNative.soundTheme")
        soundCache.removeAll()
    }

    func play(_ event: String) {
        guard let relativePath = soundTheme?.sounds[event] else { return }
        let url = root
            .appendingPathComponent("sound-themes", isDirectory: true)
            .appendingPathComponent(soundTheme?.id ?? "", isDirectory: true)
            .appendingPathComponent(relativePath)
        let key = url.standardizedFileURL.path
        let sound = soundCache[key] ?? NSSound(contentsOf: url, byReference: false)
        guard let sound else { return }
        soundCache[key] = sound
        sound.stop()
        sound.currentTime = 0
        sound.play()
    }

    private func loadFiles<T: Decodable>(in directory: URL, as type: T.Type) -> [T] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? JSONDecoder().decode(type, from: data)
            }
    }
}

extension Color {
    init(kandoHex: String) {
        let cleaned = kandoHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let hasAlpha = cleaned.count == 8
        let red = Double((value >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let green = Double((value >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let blue = Double((value >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let alpha = hasAlpha ? Double(value & 0xFF) / 255 : 1
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
