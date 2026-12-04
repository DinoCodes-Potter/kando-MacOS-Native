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

    func testWorkflowSlotsMirrorKandoItemKinds() {
        let root = Set(KandoWorkflowSlot.allCases.filter { $0.isAvailable(for: .root) })
        let button = Set(KandoWorkflowSlot.allCases.filter { $0.isAvailable(for: .button) })
        let submenu = Set(KandoWorkflowSlot.allCases.filter { $0.isAvailable(for: .submenu) })

        XCTAssertEqual(root, [.activateWorkflow, .scrollUpWorkflow, .scrollDownWorkflow])
        XCTAssertEqual(button, [.selectWorkflow, .hoverWorkflow, .scrollUpWorkflow, .scrollDownWorkflow])
        XCTAssertEqual(submenu, [.openWorkflow, .activateWorkflow, .hoverWorkflow, .scrollUpWorkflow, .scrollDownWorkflow])
    }

    func testAllWorkflowSlotsRoundTripAndPreserveActionOrder() throws {
        let json = """
        {
          "type": "submenu",
          "name": "Tools",
          "icon": "folder",
          "iconTheme": "kando",
          "openWorkflow": {
            "quickSelectKey": "o",
            "actions": [
              {"type": "delay", "duration": 0.15},
              {"type": "open-uri", "uri": "https://kando.menu"}
            ]
          },
          "activateWorkflow": {"actions": [{"type": "close-menu"}]},
          "hoverWorkflow": {"actions": [{"type": "set-clipboard", "text": "hover"}]},
          "scrollUpWorkflow": {"actions": [{"type": "open-settings"}]},
          "scrollDownWorkflow": {"actions": [{"type": "close-submenu"}]},
          "children": []
        }
        """
        let item = try JSONDecoder().decode(KandoMenuItem.self, from: Data(json.utf8))
        XCTAssertEqual(item.openWorkflow?.quickSelectKey, "o")
        XCTAssertEqual(item.openWorkflow?.actions.map(\.type), ["delay", "open-uri"])
        XCTAssertEqual(item.activateWorkflow?.actions.first?.type, "close-menu")
        XCTAssertEqual(item.hoverWorkflow?.actions.first?.type, "set-clipboard")
        XCTAssertEqual(item.scrollUpWorkflow?.actions.first?.type, "open-settings")
        XCTAssertEqual(item.scrollDownWorkflow?.actions.first?.type, "close-submenu")

        let encoded = try JSONEncoder().encode(item)
        let roundTripped = try JSONDecoder().decode(KandoMenuItem.self, from: encoded)
        XCTAssertEqual(roundTripped.openWorkflow?.actions.map(\.type), ["delay", "open-uri"])
        XCTAssertEqual(roundTripped.scrollDownWorkflow?.actions.first?.type, "close-submenu")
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
