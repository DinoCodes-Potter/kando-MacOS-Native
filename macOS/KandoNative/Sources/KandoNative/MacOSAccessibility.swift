import AppKit
import ApplicationServices
import CoreGraphics

struct NativeWindowContext {
    var appName: String
    var windowName: String
    var pointerX: Double
    var pointerY: Double
}

enum MacOSAccessibility {
    static func isTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func currentContext() -> NativeWindowContext {
        let app = NSWorkspace.shared.frontmostApplication
        let appName = app?.localizedName ?? ""
        var windowName = ""

        if let app, isTrusted(prompt: false) {
            let element = AXUIElementCreateApplication(app.processIdentifier)
            var focused: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &focused) == .success,
               let focused,
               CFGetTypeID(focused) == AXUIElementGetTypeID() {
                let focusedWindow = unsafeBitCast(focused, to: AXUIElement.self)
                var title: CFTypeRef?
                if AXUIElementCopyAttributeValue(focusedWindow, kAXTitleAttribute as CFString, &title) == .success {
                    windowName = title as? String ?? ""
                }
            }
        }

        let point = NSEvent.mouseLocation
        let primary = NSScreen.screens.first?.frame ?? .zero
        return NativeWindowContext(
            appName: appName,
            windowName: windowName,
            pointerX: point.x - primary.minX,
            pointerY: primary.maxY - point.y
        )
    }

    static func matches(_ condition: KandoMenuConditions?, context: NativeWindowContext) -> Bool {
        guard let condition else { return true }
        if let appName = condition.appName, !matchesText(appName, value: context.appName) { return false }
        if let windowName = condition.windowName, !matchesText(windowName, value: context.windowName) { return false }

        if let area = condition.screenArea {
            if let min = area.xMin, context.pointerX < min { return false }
            if let max = area.xMax, context.pointerX > max { return false }
            if let min = area.yMin, context.pointerY < min { return false }
            if let max = area.yMax, context.pointerY > max { return false }
        }
        return true
    }

    static func specificity(_ condition: KandoMenuConditions?) -> Int {
        guard let condition else { return 0 }
        var score = 0
        if condition.appName != nil { score += 1 }
        if condition.windowName != nil { score += 1 }
        if condition.screenArea != nil { score += 1 }
        return score
    }

    static func focusWindow(appName: String?, windowName: String?) -> Bool {
        guard isTrusted(prompt: true) else { return false }
        let apps = NSWorkspace.shared.runningApplications
        let app = apps.first { candidate in
            let name = candidate.localizedName ?? ""
            return appName.map { matchesText($0, value: name) } ?? true
        }
        guard let app else { return false }

        let application = AXUIElementCreateApplication(app.processIdentifier)
        var windowsValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &windowsValue) == .success,
              let windows = windowsValue as? [AXUIElement] else {
            app.activate(options: [.activateIgnoringOtherApps])
            return true
        }

        let target = windows.first { window in
            guard let windowName else { return true }
            var title: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &title) == .success else {
                return false
            }
            return matchesText(windowName, value: title as? String ?? "")
        }
        guard let target else { return false }

        _ = AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        _ = AXUIElementSetAttributeValue(target, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        app.activate(options: [.activateIgnoringOtherApps])
        return true
    }

    private static func matchesText(_ pattern: String, value: String) -> Bool {
        guard !pattern.isEmpty else { return true }
        if pattern.hasPrefix("/"), let closing = pattern.lastIndex(of: "/"), closing > pattern.startIndex {
            let expression = String(pattern[pattern.index(after: pattern.startIndex)..<closing])
            let flags = String(pattern[pattern.index(after: closing)...])
            var options: NSRegularExpression.Options = []
            if flags.contains("i") { options.insert(.caseInsensitive) }
            if flags.contains("m") { options.insert(.anchorsMatchLines) }
            if let regex = try? NSRegularExpression(pattern: expression, options: options) {
                let range = NSRange(value.startIndex..<value.endIndex, in: value)
                return regex.firstMatch(in: value, range: range) != nil
            }
            return false
        }
        return value.localizedCaseInsensitiveContains(pattern)
    }
}
