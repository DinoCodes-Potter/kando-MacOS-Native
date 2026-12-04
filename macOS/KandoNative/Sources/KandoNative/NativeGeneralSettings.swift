import Combine
import Foundation

struct NativeGeneralSettings: Codable {
    var version = "3.0.1"
    var locale = "auto"
    var showIntroductionDialog = true
    var menuTheme = "default"
    var darkMenuTheme = "default"
    var menuThemeColors: [String: [String: String]] = [:]
    var darkMenuThemeColors: [String: [String: String]] = [:]
    var enableDarkModeForMenuThemes = false
    var enableSelectionWedges = false
    var underlineQuickSelectKey = true
    var drawQuickSelectKey = false
    var fadeInDuration = 75.0
    var fadeOutDuration = 100.0
    var enableMenuAnimations = true
    var enablePointerReactiveEffects = true
    var soundTheme = "none"
    var soundVolume = 0.5
    var enableVersionCheck = true
    var settingsWindowColorScheme = "system"
    var settingsWindowFlavor = "auto"
    var trayIconFlavor = "color"
    var lazyInitialization = false
    var zoomFactor = 1.0
    var hideSettingsButton = false
    var settingsButtonPosition = "bottom-right"
    var maxSelectionRadius = 0.0
    var centerDeadZone = 50.0
    var minParentDistance = 150.0
    var dragThreshold = 15.0
    var keepInputFocus = false
    var hideOnFocusOut = true
    var enableMarkingMode = true
    var enableTurboMode = true
    var warpMouse = true
    var returnPointerToMenuOpeningPosition = false
    var hoverModeNeedsConfirmation = false
    var triggerCenterClickOnKeyRelease = false
    var gestureMinStrokeLength = 150.0
    var gestureMinStrokeAngle = 20.0
    var gestureJitterThreshold = 10.0
    var gesturePauseTimeout = 100.0
    var fixedStrokeLength = 0.0
    var rightMouseButtonBehavior = "close"
    var middleMouseButtonBehavior = "select"
    var enableGamepad = true
    var gamepadBackButton = 1
    var gamepadCloseButton = 2
    var sameShortcutBehavior = "nothing"
    var useDefaultOsShowSettingsHotkey = true
    var enableAchievements = true
    var enableAchievementNotifications = true
    var toggleShortcutsShortcut = ""

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case version, locale, showIntroductionDialog, menuTheme, darkMenuTheme
        case menuThemeColors, darkMenuThemeColors, enableDarkModeForMenuThemes
        case enableSelectionWedges, underlineQuickSelectKey, drawQuickSelectKey
        case fadeInDuration, fadeOutDuration, enableMenuAnimations, enablePointerReactiveEffects
        case soundTheme, soundVolume, enableVersionCheck, settingsWindowColorScheme
        case settingsWindowFlavor, trayIconFlavor, lazyInitialization, zoomFactor
        case hideSettingsButton, settingsButtonPosition, maxSelectionRadius, centerDeadZone
        case minParentDistance, dragThreshold, keepInputFocus, hideOnFocusOut
        case enableMarkingMode, enableTurboMode, warpMouse, returnPointerToMenuOpeningPosition
        case hoverModeNeedsConfirmation, triggerCenterClickOnKeyRelease
        case gestureMinStrokeLength, gestureMinStrokeAngle, gestureJitterThreshold
        case gesturePauseTimeout, fixedStrokeLength, rightMouseButtonBehavior
        case middleMouseButtonBehavior, enableGamepad, gamepadBackButton, gamepadCloseButton
        case sameShortcutBehavior, useDefaultOsShowSettingsHotkey, enableAchievements
        case enableAchievementNotifications, toggleShortcutsShortcut
    }

    init() {}

    init(from decoder: Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(String.self, forKey: .version) ?? version
        locale = try values.decodeIfPresent(String.self, forKey: .locale) ?? locale
        showIntroductionDialog = try values.decodeIfPresent(Bool.self, forKey: .showIntroductionDialog) ?? showIntroductionDialog
        menuTheme = try values.decodeIfPresent(String.self, forKey: .menuTheme) ?? menuTheme
        darkMenuTheme = try values.decodeIfPresent(String.self, forKey: .darkMenuTheme) ?? darkMenuTheme
        menuThemeColors = try values.decodeIfPresent([String: [String: String]].self, forKey: .menuThemeColors) ?? menuThemeColors
        darkMenuThemeColors = try values.decodeIfPresent([String: [String: String]].self, forKey: .darkMenuThemeColors) ?? darkMenuThemeColors
        enableDarkModeForMenuThemes = try values.decodeIfPresent(Bool.self, forKey: .enableDarkModeForMenuThemes) ?? enableDarkModeForMenuThemes
        enableSelectionWedges = try values.decodeIfPresent(Bool.self, forKey: .enableSelectionWedges) ?? enableSelectionWedges
        underlineQuickSelectKey = try values.decodeIfPresent(Bool.self, forKey: .underlineQuickSelectKey) ?? underlineQuickSelectKey
        drawQuickSelectKey = try values.decodeIfPresent(Bool.self, forKey: .drawQuickSelectKey) ?? drawQuickSelectKey
        fadeInDuration = try values.decodeIfPresent(Double.self, forKey: .fadeInDuration) ?? fadeInDuration
        fadeOutDuration = try values.decodeIfPresent(Double.self, forKey: .fadeOutDuration) ?? fadeOutDuration
        enableMenuAnimations = try values.decodeIfPresent(Bool.self, forKey: .enableMenuAnimations) ?? enableMenuAnimations
        enablePointerReactiveEffects = try values.decodeIfPresent(Bool.self, forKey: .enablePointerReactiveEffects) ?? enablePointerReactiveEffects
        soundTheme = try values.decodeIfPresent(String.self, forKey: .soundTheme) ?? soundTheme
        soundVolume = try values.decodeIfPresent(Double.self, forKey: .soundVolume) ?? soundVolume
        enableVersionCheck = try values.decodeIfPresent(Bool.self, forKey: .enableVersionCheck) ?? enableVersionCheck
        settingsWindowColorScheme = try values.decodeIfPresent(String.self, forKey: .settingsWindowColorScheme) ?? settingsWindowColorScheme
        settingsWindowFlavor = try values.decodeIfPresent(String.self, forKey: .settingsWindowFlavor) ?? settingsWindowFlavor
        trayIconFlavor = try values.decodeIfPresent(String.self, forKey: .trayIconFlavor) ?? trayIconFlavor
        lazyInitialization = try values.decodeIfPresent(Bool.self, forKey: .lazyInitialization) ?? lazyInitialization
        zoomFactor = try values.decodeIfPresent(Double.self, forKey: .zoomFactor) ?? zoomFactor
        hideSettingsButton = try values.decodeIfPresent(Bool.self, forKey: .hideSettingsButton) ?? hideSettingsButton
        settingsButtonPosition = try values.decodeIfPresent(String.self, forKey: .settingsButtonPosition) ?? settingsButtonPosition
        maxSelectionRadius = try values.decodeIfPresent(Double.self, forKey: .maxSelectionRadius) ?? maxSelectionRadius
        centerDeadZone = try values.decodeIfPresent(Double.self, forKey: .centerDeadZone) ?? centerDeadZone
        minParentDistance = try values.decodeIfPresent(Double.self, forKey: .minParentDistance) ?? minParentDistance
        dragThreshold = try values.decodeIfPresent(Double.self, forKey: .dragThreshold) ?? dragThreshold
        keepInputFocus = try values.decodeIfPresent(Bool.self, forKey: .keepInputFocus) ?? keepInputFocus
        hideOnFocusOut = try values.decodeIfPresent(Bool.self, forKey: .hideOnFocusOut) ?? hideOnFocusOut
        enableMarkingMode = try values.decodeIfPresent(Bool.self, forKey: .enableMarkingMode) ?? enableMarkingMode
        enableTurboMode = try values.decodeIfPresent(Bool.self, forKey: .enableTurboMode) ?? enableTurboMode
        warpMouse = try values.decodeIfPresent(Bool.self, forKey: .warpMouse) ?? warpMouse
        returnPointerToMenuOpeningPosition = try values.decodeIfPresent(Bool.self, forKey: .returnPointerToMenuOpeningPosition) ?? returnPointerToMenuOpeningPosition
        hoverModeNeedsConfirmation = try values.decodeIfPresent(Bool.self, forKey: .hoverModeNeedsConfirmation) ?? hoverModeNeedsConfirmation
        triggerCenterClickOnKeyRelease = try values.decodeIfPresent(Bool.self, forKey: .triggerCenterClickOnKeyRelease) ?? triggerCenterClickOnKeyRelease
        gestureMinStrokeLength = try values.decodeIfPresent(Double.self, forKey: .gestureMinStrokeLength) ?? gestureMinStrokeLength
        gestureMinStrokeAngle = try values.decodeIfPresent(Double.self, forKey: .gestureMinStrokeAngle) ?? gestureMinStrokeAngle
        gestureJitterThreshold = try values.decodeIfPresent(Double.self, forKey: .gestureJitterThreshold) ?? gestureJitterThreshold
        gesturePauseTimeout = try values.decodeIfPresent(Double.self, forKey: .gesturePauseTimeout) ?? gesturePauseTimeout
        fixedStrokeLength = try values.decodeIfPresent(Double.self, forKey: .fixedStrokeLength) ?? fixedStrokeLength
        rightMouseButtonBehavior = try values.decodeIfPresent(String.self, forKey: .rightMouseButtonBehavior) ?? rightMouseButtonBehavior
        middleMouseButtonBehavior = try values.decodeIfPresent(String.self, forKey: .middleMouseButtonBehavior) ?? middleMouseButtonBehavior
        enableGamepad = try values.decodeIfPresent(Bool.self, forKey: .enableGamepad) ?? enableGamepad
        gamepadBackButton = try values.decodeIfPresent(Int.self, forKey: .gamepadBackButton) ?? gamepadBackButton
        gamepadCloseButton = try values.decodeIfPresent(Int.self, forKey: .gamepadCloseButton) ?? gamepadCloseButton
        sameShortcutBehavior = try values.decodeIfPresent(String.self, forKey: .sameShortcutBehavior) ?? sameShortcutBehavior
        useDefaultOsShowSettingsHotkey = try values.decodeIfPresent(Bool.self, forKey: .useDefaultOsShowSettingsHotkey) ?? useDefaultOsShowSettingsHotkey
        enableAchievements = try values.decodeIfPresent(Bool.self, forKey: .enableAchievements) ?? enableAchievements
        enableAchievementNotifications = try values.decodeIfPresent(Bool.self, forKey: .enableAchievementNotifications) ?? enableAchievementNotifications
        toggleShortcutsShortcut = try values.decodeIfPresent(String.self, forKey: .toggleShortcutsShortcut) ?? toggleShortcutsShortcut
    }
}

@MainActor
final class NativeGeneralSettingsStore: ObservableObject {
    static let shared = NativeGeneralSettingsStore()

    @Published var settings: NativeGeneralSettings {
        didSet { save() }
    }

    private let fileURL: URL

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("KandoNative", isDirectory: true)
        fileURL = directory.appendingPathComponent("general-settings-v2.json")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: fileURL),
           let existing = try? JSONDecoder().decode(NativeGeneralSettings.self, from: data) {
            settings = existing
        } else {
            settings = NativeGeneralSettings()
            save()
        }
    }

    func update(_ change: (inout NativeGeneralSettings) -> Void) {
        var updated = settings
        change(&updated)
        settings = updated
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try encoder.encode(settings)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Kando Native could not save preferences: %@", error.localizedDescription)
        }
    }
}
