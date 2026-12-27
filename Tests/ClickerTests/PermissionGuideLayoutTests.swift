import XCTest
@testable import Clicker

final class PermissionGuideLayoutTests: XCTestCase {
    let main = CGRect(x: 0, y: 40, width: 1440, height: 830)
    let left = CGRect(x: -1280, y: 100, width: 1280, height: 950)

    func testFollowsSettingsAcrossDisplaysAndResizes() {
        let window = CGRect(x: 200, y: 100, width: 716, height: 625)
        let screens = [main, left]
        XCTAssertEqual(PermissionGuideLayout.frame(window: window, primaryTop: 900, screens: screens, height: 104),
                       CGRect(x: 424, y: 191, width: 484, height: 104))
        let moved = CGRect(x: -1100, y: -100, width: 800, height: 700)
        XCTAssertEqual(PermissionGuideLayout.frame(window: moved, primaryTop: 900, screens: screens, height: 104),
                       CGRect(x: -828, y: 316, width: 520, height: 104))
    }

    func testConstrainsToVisibleAreaAndSkipsSmallDialogs() {
        let clipped = CGRect(x: 950, y: 400, width: 716, height: 625)
        XCTAssertEqual(PermissionGuideLayout.frame(window: clipped, primaryTop: 900, screens: [main], height: 104),
                       CGRect(x: 1042, y: 56, width: 390, height: 104))
        XCTAssertNil(PermissionGuideLayout.frame(window: CGRect(x: 200, y: 100, width: 300, height: 200),
                                                 primaryTop: 900, screens: [main], height: 104))
    }
}
