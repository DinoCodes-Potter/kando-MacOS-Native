import Foundation
import XCTest
@testable import KandoNative

final class NativeRuntimeCompatibilityTests: XCTestCase {
    func testMenuConditionMatchesApplicationRegexAndWindowSubstring() {
        let context = NativeWindowContext(
            appName: "Visual Studio Code",
            windowName: "KandoNative — ActionExecutor.swift",
            pointerX: 640,
            pointerY: 420
        )
        let condition = KandoMenuConditions(
            windowName: "ActionExecutor",
            appName: "/visual studio (code|insiders)/i",
            screenArea: KandoScreenArea(xMin: 100, xMax: 900, yMin: 100, yMax: 700)
        )

        XCTAssertTrue(MacOSAccessibility.matches(condition, context: context))
        XCTAssertEqual(MacOSAccessibility.specificity(condition), 3)
    }

    func testMenuConditionRejectsOutsideScreenArea() {
        let context = NativeWindowContext(
            appName: "Finder",
            windowName: "Desktop",
            pointerX: 1400,
            pointerY: 100
        )
        let condition = KandoMenuConditions(
            windowName: nil,
            appName: "Finder",
            screenArea: KandoScreenArea(xMin: 0, xMax: 1000, yMin: nil, yMax: nil)
        )

        XCTAssertFalse(MacOSAccessibility.matches(condition, context: context))
    }

    func testAllUpstreamWorkflowActionTypesDecode() throws {
        let json = """
        [
          {"type":"close-menu"},
          {"type":"close-submenu"},
          {"type":"delay","duration":0.25},
          {"type":"execute-command","command":"open -a Finder","detached":true,"isolated":false},
          {"type":"execute-macro","macro":[{"type":"keyDown","key":"Command","delay":10},{"type":"keyUp","key":"Command","delay":10}]},
          {"type":"focus-window","appName":"Finder","windowName":"Desktop"},
          {"type":"inhibit-shortcuts"},
          {"type":"open-file","path":"/Applications"},
          {"type":"open-menu","menu":"Work"},
          {"type":"open-settings"},
          {"type":"open-uri","uri":"https://kando.menu"},
          {"type":"set-clipboard","text":"Kando Native"},
          {"type":"send-websocket-message","url":"wss://localhost:9000","message":"hello"},
          {"type":"send-tcp-message","host":"127.0.0.1","port":23,"message":"hello","appendNewline":true},
          {"type":"simulate-hotkey","hotkey":"Command+Space"}
        ]
        """
        let actions = try JSONDecoder().decode([KandoAction].self, from: Data(json.utf8))
        XCTAssertEqual(actions.count, 15)
        XCTAssertEqual(actions.map(\.type), [
            "close-menu", "close-submenu", "delay", "execute-command", "execute-macro",
            "focus-window", "inhibit-shortcuts", "open-file", "open-menu", "open-settings",
            "open-uri", "set-clipboard", "send-websocket-message", "send-tcp-message",
            "simulate-hotkey"
        ])
        XCTAssertEqual(actions[4].macro?.count, 2)
        XCTAssertEqual(actions[13].port, 23)
        XCTAssertEqual(actions[13].appendNewline, true)
    }
}
