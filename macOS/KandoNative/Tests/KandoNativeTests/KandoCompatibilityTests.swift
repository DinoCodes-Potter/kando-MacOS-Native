import Foundation
import XCTest
@testable import KandoNative

final class KandoCompatibilityTests: XCTestCase {
    func testDecodeAndEncodeExportedMenuWithNestedSubmenu() throws {
        let json = """
        {
          "version": "3.0.1",
          "menu": {
            "root": {
              "type": "root", "name": "Workflow Root", "icon": "apps",
              "iconTheme": "material-symbols-rounded",
              "children": [{
                "type": "submenu", "name": "Development", "icon": "code",
                "iconTheme": "material-symbols-rounded",
                "children": [{
                  "type": "button", "name": "Open repository", "icon": "github",
                  "iconTheme": "material-symbols-rounded",
                  "selectWorkflow": {
                    "quickSelectKey": "r",
                    "actions": [
                      {"type": "open-uri", "uri": "https://github.com/kando-menu/kando"},
                      {"type": "delay", "duration": 0.1},
                      {"type": "set-clipboard", "text": "Kando Native"}
                    ]
                  }
                }]
              }]
            },
            "shortcut": "Control+Space",
            "useFixedPosition": false,
            "fixedMenuPosition": {"x": 0.5, "y": 0.5},
            "anchored": false,
            "hoverMode": false,
            "tags": ["favs"]
          }
        }
        """
        let exported = try JSONDecoder().decode(KandoExport.self, from: Data(json.utf8))
        XCTAssertEqual(exported.menu.root.name, "Workflow Root")
        XCTAssertEqual(exported.menu.root.children?.first?.type, .submenu)
        XCTAssertEqual(exported.menu.root.children?.first?.children?.first?.selectWorkflow?.actions.count, 3)

        let encoded = try JSONEncoder().encode(exported)
        let decodedAgain = try JSONDecoder().decode(KandoExport.self, from: encoded)
        XCTAssertEqual(decodedAgain.menu.root.children?.first?.children?.first?.name, "Open repository")
        XCTAssertEqual(decodedAgain.menu.shortcut, "Control+Space")
    }

    func testMenuSettingsAcceptDefaultedCollectionTags() throws {
        let json = """
        {
          "version": "3.0.1",
          "menus": [{
            "root": {
              "type": "root", "name": "Minimal", "icon": "apps",
              "iconTheme": "material-symbols-rounded", "children": []
            }
          }],
          "collections": [{
            "name": "Favorites", "icon": "favorite",
            "iconTheme": "material-symbols-rounded"
          }]
        }
        """
        let document = try JSONDecoder().decode(KandoDocument.self, from: Data(json.utf8))
        XCTAssertEqual(document.menus.count, 1)
        XCTAssertEqual(document.collections.first?.tags, [])
        XCTAssertEqual(document.menus.first?.shortcut, "")
        XCTAssertEqual(document.menus.first?.fixedMenuPosition, MenuPosition(x: 0.5, y: 0.5))
    }

    func testMinimalCloseActionDecodes() throws {
        let json = """
        {
          "type": "button", "name": "Close", "icon": "close",
          "iconTheme": "kando",
          "selectWorkflow": {"actions": [{"type": "close-menu"}]}
        }
        """
        let item = try JSONDecoder().decode(KandoMenuItem.self, from: Data(json.utf8))
        XCTAssertEqual(item.selectWorkflow?.actions.first?.type, "close-menu")
        XCTAssertNil(item.selectWorkflow?.actions.first?.uri)
    }
}
