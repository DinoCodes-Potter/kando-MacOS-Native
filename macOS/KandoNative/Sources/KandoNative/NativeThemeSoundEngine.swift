import AVFoundation
import AppKit
import Combine
import Foundation
import SwiftUI

struct NativeKandoThemeLayer: Decodable {
    var `class`: String
    var content: String
}

struct NativeKandoMenuThemeDescription: Decodable {
    var name: String
    var author: String?
    var themeVersion: String?
    var engineVersion: Int?
    var license: String?
    var maxMenuRadius: Double?
    var centerTextWrapWidth: Double?
    var drawChildrenBelow: Bool?
    var drawCenterText: Bool?
    var drawSelectionWedges: Bool?
    var drawWedgeSeparators: Bool?
    var colors: [String: String]?
    var layers: [NativeKandoThemeLayer]?
}

struct NativeMenuTheme: Identifiable {
    var id: String
    var name: String
    var background: String
    var center: String
    var wedge: String
    var selectedWedge: String
    var separator: String
    var text: String
    var selectedText: String
    var maxMenuRadius: Double?
    var centerTextWrapWidth: Double?
    var drawChildrenBelow: Bool?
    var drawCenterText: Bool?
    var drawSelectionWedges: Bool?
    var drawWedgeSeparators: Bool?
    var layers: [NativeKandoThemeLayer]?
    var cssFileURL: URL?

    // Native rendering of Kando's bundled default theme. The original default uses
    // white circular nodes, charcoal borders, a soft pink hover state and a translucent
    // annular selection overlay on a transparent canvas.
    static let system = NativeMenuTheme(
        id: "system",
        name: "Default (Kando)",
        background: "#FFFFFFFF",
        center: "#FFFFFFFF",
        wedge: "#00000033",
        selectedWedge: "#FFC8C8FF",
        separator: "#6D6D6DFF",
        text: "#3C3C3CFF",
        selectedText: "#3C3C3CFF",
        maxMenuRadius: 160,
        centerTextWrapWidth: 95,
        drawChildrenBelow: true,
        drawCenterText: true,
        drawSelectionWedges: true,
        drawWedgeSeparators: false
    )
}

struct NativeSoundEffect: Decodable {
    var file: String
    var volume: Double?
    var minPitch: Double?
    var maxPitch: Double?

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let file = try? single.decode(String.self) {
            self.file = file
            volume = nil
            minPitch = nil
            maxPitch = nil
            return
        }

        let values = try decoder.container(keyedBy: CodingKeys.self)
        file = try values.decode(String.self, forKey: .file)
        volume = try values.decodeIfPresent(Double.self, forKey: .volume)
        minPitch = try values.decodeIfPresent(Double.self, forKey: .minPitch)
        maxPitch = try values.decodeIfPresent(Double.self, forKey: .maxPitch)
    }

    private enum CodingKeys: String, CodingKey {
        case file, volume, minPitch, maxPitch
    }
}

struct NativeSoundTheme: Identifiable {
    var id: String
    var name: String
    var author: String?
    var license: String?
    var themeVersion: String?
    var engineVersion: Int?
    var sounds: [String: NativeSoundEffect]
    var directoryURL: URL
}

@MainActor
final class NativeThemeSoundEngine: ObservableObject {
    static let shared = NativeThemeSoundEngine()

    @Published private(set) var theme: NativeMenuTheme = .system
    @Published private(set) var soundTheme: NativeSoundTheme?
    @Published private(set) var availableThemes: [NativeMenuTheme] = [.system]
    @Published private(set) var availableSoundThemes: [NativeSoundTheme] = []
    @Published private(set) var soundVolume: Double = 0.5

    private let root: URL
    private var players: [String: AVAudioPlayer] = [:]
    private var themeCSSByID: [String: String] = [:]

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        root = support.appendingPathComponent("KandoNative", isDirectory: true)
        soundVolume = UserDefaults.standard.object(forKey: "KandoNative.soundVolume") as? Double ?? 0.5
        reload()
    }

    func reload() {
        let paletteDirectory = root.appendingPathComponent("themes", isDirectory: true)
        let kandoMenuThemesDirectory = root.appendingPathComponent("menu-themes", isDirectory: true)
        let soundThemesDirectory = root.appendingPathComponent("sound-themes", isDirectory: true)

        [paletteDirectory, kandoMenuThemesDirectory, soundThemesDirectory].forEach {
            try? FileManager.default.createDirectory(at: $0, withIntermediateDirectories: true)
        }

        var themes: [NativeMenuTheme] = [.system]
        themes += loadNativePaletteThemes(in: paletteDirectory)
        let upstreamThemes = loadKandoMenuThemes(in: kandoMenuThemesDirectory)
        themes += upstreamThemes.map(\.palette)
        themeCSSByID = Dictionary(uniqueKeysWithValues: upstreamThemes.compactMap { entry in
            guard let css = entry.css else { return nil }
            return (entry.palette.id, css)
        })
        availableThemes = themes

        availableSoundThemes = loadSoundThemes(in: soundThemesDirectory)
        let savedTheme = UserDefaults.standard.string(forKey: "KandoNative.menuTheme") ?? "system"
        theme = availableThemes.first(where: { $0.id == savedTheme }) ?? .system
        let savedSound = UserDefaults.standard.string(forKey: "KandoNative.soundTheme")
        soundTheme = availableSoundThemes.first(where: { $0.id == savedSound })
        players.removeAll()
    }

    func selectTheme(_ id: String) {
        theme = availableThemes.first(where: { $0.id == id }) ?? .system
        UserDefaults.standard.set(theme.id, forKey: "KandoNative.menuTheme")
    }

    func selectSoundTheme(_ id: String?) {
        guard let id, id != "none" else {
            soundTheme = nil
            UserDefaults.standard.removeObject(forKey: "KandoNative.soundTheme")
            players.removeAll()
            NativeGeneralSettingsStore.shared.update { $0.soundTheme = "none" }
            return
        }
        soundTheme = availableSoundThemes.first(where: { $0.id == id })
        UserDefaults.standard.set(soundTheme?.id, forKey: "KandoNative.soundTheme")
        NativeGeneralSettingsStore.shared.update { $0.soundTheme = id }
        players.removeAll()
    }

    func setSoundVolume(_ value: Double) {
        soundVolume = min(max(value, 0), 1)
        UserDefaults.standard.set(soundVolume, forKey: "KandoNative.soundVolume")
        NativeGeneralSettingsStore.shared.update { $0.soundVolume = soundVolume }
    }

    func applyGeneralSettings(_ settings: NativeGeneralSettings) {
        soundVolume = min(max(settings.soundVolume, 0), 1)
        if settings.soundTheme == "none" {
            soundTheme = nil
        } else {
            soundTheme = availableSoundThemes.first(where: { $0.id == settings.soundTheme })
        }
        if let selected = availableThemes.first(where: { $0.id == settings.menuTheme }) {
            theme = selected
        }
    }

    /// Accepts Kando interaction names. Legacy aliases are retained for older native builds.
    func play(_ event: String) {
        guard let soundTheme else { return }
        let canonical = Self.canonicalEvent(event)
        guard let effect = soundTheme.sounds[canonical] else { return }

        let url = soundTheme.directoryURL.appendingPathComponent(effect.file).standardizedFileURL
        guard url.path.hasPrefix(soundTheme.directoryURL.standardizedFileURL.path + "/") else { return }
        let key = url.path

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.enableRate = true
            let minPitch = Float(effect.minPitch ?? 1)
            let maxPitch = Float(effect.maxPitch ?? 1)
            let lower = min(minPitch, maxPitch)
            let upper = max(minPitch, maxPitch)
            player.rate = min(max(Float.random(in: lower...upper), 0.5), 2)
            player.volume = Float(soundVolume * min(max(effect.volume ?? 1, 0), 1))
            player.prepareToPlay()
            players[key] = player
            player.play()
        } catch {
            // Missing or unsupported theme audio should not interrupt menu interaction.
        }
    }

    private static func canonicalEvent(_ event: String) -> String {
        switch event {
        case "open": return "openMenu"
        case "close": return "closeMenu"
        case "submenu": return "openSubmenu"
        case "back": return "closeSubmenu"
        case "select": return "selectButton"
        case "hover": return "hoverButton"
        default: return event
        }
    }

    private func loadNativePaletteThemes(in directory: URL) -> [NativeMenuTheme] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url),
                      let value = try? JSONDecoder().decode(NativePaletteThemeFile.self, from: data) else {
                    return nil
                }
                return NativeMenuTheme(
                    id: value.id,
                    name: value.name,
                    background: value.background,
                    center: value.center,
                    wedge: value.wedge,
                    selectedWedge: value.selectedWedge,
                    separator: value.separator,
                    text: value.text,
                    selectedText: value.selectedText
                )
            }
    }

    private func loadKandoMenuThemes(in directory: URL) -> [(palette: NativeMenuTheme, css: String?)] {
        guard let folders = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return folders.compactMap { folder in
            let json5 = folder.appendingPathComponent("theme.json5")
            let json = folder.appendingPathComponent("theme.json")
            let descriptorURL = FileManager.default.fileExists(atPath: json5.path) ? json5 : json
            guard let data = try? Data(contentsOf: descriptorURL),
                  let description = try? NativeJSON5.decode(NativeKandoMenuThemeDescription.self, from: data) else {
                return nil
            }

            let colors = description.colors ?? [:]
            let palette = NativeMenuTheme(
                id: folder.lastPathComponent,
                name: description.name,
                background: colors["background-color"] ?? "#202124E8",
                center: colors["background-color"] ?? "#FFFFFF22",
                wedge: colors["wedge-color"] ?? "#FFFFFF12",
                selectedWedge: colors["hover-color"] ?? "#0A84FFFF",
                separator: colors["border-color"] ?? "#FFFFFF33",
                text: colors["text-color"] ?? "#F5F5F7FF",
                selectedText: colors["text-color"] ?? "#FFFFFFFF",
                maxMenuRadius: description.maxMenuRadius ?? 150,
                centerTextWrapWidth: description.centerTextWrapWidth ?? 90,
                drawChildrenBelow: description.drawChildrenBelow ?? true,
                drawCenterText: description.drawCenterText ?? true,
                drawSelectionWedges: description.drawSelectionWedges ?? false,
                drawWedgeSeparators: description.drawWedgeSeparators ?? false,
                layers: description.layers,
                cssFileURL: folder.appendingPathComponent("theme.css")
            )
            let cssURL = folder.appendingPathComponent("theme.css")
            let css = try? String(contentsOf: cssURL, encoding: .utf8)
            return (palette, css)
        }
    }

    private func loadSoundThemes(in directory: URL) -> [NativeSoundTheme] {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var themes: [NativeSoundTheme] = []
        for entry in entries {
            if (try? entry.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                let json5 = entry.appendingPathComponent("theme.json5")
                let json = entry.appendingPathComponent("theme.json")
                let descriptor = FileManager.default.fileExists(atPath: json5.path) ? json5 : json
                if let data = try? Data(contentsOf: descriptor),
                   let decoded = try? NativeJSON5.decode(NativeSoundThemeDescriptor.self, from: data) {
                    themes.append(NativeSoundTheme(
                        id: entry.lastPathComponent,
                        name: decoded.name,
                        author: decoded.author,
                        license: decoded.license,
                        themeVersion: decoded.themeVersion,
                        engineVersion: decoded.engineVersion,
                        sounds: decoded.sounds,
                        directoryURL: entry
                    ))
                }
            } else if entry.pathExtension.lowercased() == "json",
                      let data = try? Data(contentsOf: entry),
                      let decoded = try? NativeJSON5.decode(NativeSoundThemeDescriptor.self, from: data) {
                let folder = directory.appendingPathComponent(entry.deletingPathExtension().lastPathComponent, isDirectory: true)
                themes.append(NativeSoundTheme(
                    id: decoded.id ?? entry.deletingPathExtension().lastPathComponent,
                    name: decoded.name,
                    author: decoded.author,
                    license: decoded.license,
                    themeVersion: decoded.themeVersion,
                    engineVersion: decoded.engineVersion,
                    sounds: decoded.sounds,
                    directoryURL: folder
                ))
            }
        }
        return themes.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

private struct NativePaletteThemeFile: Decodable {
    var id: String
    var name: String
    var background: String
    var center: String
    var wedge: String
    var selectedWedge: String
    var separator: String
    var text: String
    var selectedText: String
}

private struct NativeSoundThemeDescriptor: Decodable {
    var id: String?
    var name: String
    var author: String?
    var themeVersion: String?
    var engineVersion: Int?
    var license: String?
    var sounds: [String: NativeSoundEffect]
}

extension Color {
    init(kandoHex: String) {
        let value = kandoHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if value.hasPrefix("rgb"), let start = kandoHex.firstIndex(of: "("), let end = kandoHex.lastIndex(of: ")") {
            let components = kandoHex[kandoHex.index(after: start)..<end]
                .split(separator: ",")
                .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if components.count >= 3 {
                let alpha = components.count >= 4 ? min(max(components[3], 0), 1) : 1
                self.init(
                    .sRGB,
                    red: min(max(components[0] / 255, 0), 1),
                    green: min(max(components[1] / 255, 0), 1),
                    blue: min(max(components[2] / 255, 0), 1),
                    opacity: alpha
                )
                return
            }
        }

        var hex = value
        if hex.count == 3 || hex.count == 4 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        var number: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&number)
        let hasAlpha = hex.count == 8
        let red = Double((number >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let green = Double((number >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let blue = Double((number >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let alpha = hasAlpha ? Double(number & 0xFF) / 255 : 1
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
