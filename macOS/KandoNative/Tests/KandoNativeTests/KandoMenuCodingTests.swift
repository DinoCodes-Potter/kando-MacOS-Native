import XCTest
@testable import KandoNative

final class KandoMenuCodingTests: XCTestCase {
    func testVersionedKandoMenuDocumentRoundTripsNestedItemsAndWorkflows() throws {
        let json = """
        {
          "version": "3.0.1",
          "menus": [
            {
              "root": {
                "type": "root",
                "name": "Work",
                "icon": "root.svg",
                "iconTheme": "kando",
                "children": [
                  {
                    "type": "submenu",
                    "name": "Development",
                    "icon": "folder.svg",
                    "iconTheme": "kando",
                    "angle": 120,
                    "children": [
                      {
                        "type": "button",
                        "name": "Terminal",
                        "icon": "terminal.svg",
                        "iconTheme": "kando",
                        "selectWorkflow": {
                          "quickSelectKey": "t",
                          "actions": [
                            {
                              "type": "execute-command",
                              "command": "open -a Terminal",
                              "detached": true,
                              "isolated": false
                            }
                          ]
                        }
                      }
                    ]
                  }
                ]
              },
              "shortcut": "Control+Space",
              "shortcutID": "",
              "useFixedPosition": false,
              "fixedMenuPosition": { "x": 0.5, "y": 0.5 },
              "anchored": false,
              "hoverMode": false,
              "conditions": {
                "appName": "Safari",
                "screenArea": { "xMin": 0, "xMax": 900 }
              },
              "tags": ["favorites"]
            }
          ],
          "collections": [
            {
              "name": "Favorites",
              "icon": "favorite",
              "iconTheme": "material-symbols-rounded",
              "tags": ["favorites"]
            }
          ]
        }
        """

        let document = try JSONDecoder().decode(KandoDocument.self, from: Data(json.utf8))
        XCTAssertEqual(document.version, "3.0.1")
        XCTAssertEqual(document.menus.count, 1)
        XCTAssertEqual(document.menus[0].shortcut, "Control+Space")
        XCTAssertEqual(document.menus[0].conditions?.appName, "Safari")
        XCTAssertEqual(document.collections.first?.name, "Favorites")

        let submenu = try XCTUnwrap(document.menus[0].root.children?.first)
        XCTAssertEqual(submenu.type, .submenu)
        XCTAssertEqual(submenu.angle, 120)
        let terminal = try XCTUnwrap(submenu.children?.first)
        XCTAssertEqual(terminal.name, "Terminal")
        XCTAssertEqual(terminal.selectWorkflow?.quickSelectKey, "t")
        XCTAssertEqual(terminal.selectWorkflow?.actions.first?.command, "open -a Terminal")

        let encoded = try JSONEncoder().encode(document)
        let roundTripped = try JSONDecoder().decode(KandoDocument.self, from: encoded)
        let roundTripSubmenu = try XCTUnwrap(roundTripped.menus[0].root.children?.first)
        let roundTripTerminal = try XCTUnwrap(roundTripSubmenu.children?.first)
        XCTAssertEqual(roundTripSubmenu.angle, 120)
        XCTAssertEqual(roundTripTerminal.selectWorkflow?.actions.first?.detached, true)
        XCTAssertEqual(roundTripTerminal.selectWorkflow?.actions.first?.isolated, false)
        XCTAssertEqual(roundTripTerminal.selectWorkflow?.actions.first?.command, "open -a Terminal")
    }

    func testExportedSingleMenuWrapperDecodes() throws {
        let json = """
        {
          "version": "3.0.1",
          "menu": {
            "root": {
              "type": "root",
              "name": "Quick",
              "icon": "root.svg",
              "iconTheme": "kando",
              "children": []
            },
            "shortcut": "Command+Space"
          }
        }
        """

        let exported = try JSONDecoder().decode(KandoExport.self, from: Data(json.utf8))
        XCTAssertEqual(exported.menu.root.name, "Quick")
        XCTAssertEqual(exported.menu.shortcut, "Command+Space")
    }
}
