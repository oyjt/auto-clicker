import XCTest
@testable import Clicker

final class ToolbarLayoutTests: XCTestCase {
    let size = CGSize(width: 312, height: 52)
    let main = CGRect(x: 0, y: 0, width: 1440, height: 880)

    func testDefaultIsCenteredBelowMenuBar() {
        let point = ToolbarLayout.origin(saved: nil, screens: [main], preferred: main, size: size)
        XCTAssertEqual(point.x + size.width / 2, main.midX)
        XCTAssertEqual(point.y, 812)
        XCTAssertEqual(point.y + size.height, main.maxY - 16)
    }

    func testRestoresPositionOnSecondaryDisplay() {
        let secondary = CGRect(x: -1280, y: 100, width: 1280, height: 900)
        XCTAssertEqual(ToolbarLayout.origin(saved: [-900, 600], screens: [main, secondary], preferred: main, size: size), CGPoint(x: -900, y: 600))
    }

    func testDisconnectedOrPartiallyOffscreenPositionReturnsToDefault() {
        let expected = ToolbarLayout.origin(saved: nil, screens: [main], preferred: main, size: size)
        for saved in [[-900.0, 600], [1400, 200], [500, 860]] {
            XCTAssertEqual(ToolbarLayout.origin(saved: saved, screens: [main], preferred: main, size: size), expected)
        }
    }

    func testMalformedStoredCoordinatesAreIgnored() {
        let expected = ToolbarLayout.origin(saved: nil, screens: [main], preferred: main, size: size)
        for saved in [[], [10], [1, 2, 3], [.nan, 100], [100, .infinity]] {
            XCTAssertEqual(ToolbarLayout.origin(saved: saved, screens: [main], preferred: main, size: size), expected)
        }
    }

    func testWiderToolbarKeepsSavedCenterOnItsDisplayWhenPossible() {
        let secondary = CGRect(x: -1280, y: 0, width: 1280, height: 880)
        for (center, expected) in [(1322.5, 1146.0), (117.5, 0.0), (-117.5, -294.0), (600.0, 453.0)] {
            let origin = ToolbarLayout.origin(saved: [center - 147, 200],
                                              screens: [main, secondary], preferred: main,
                                              size: CGSize(width: 294, height: 52))
            XCTAssertEqual(origin, CGPoint(x: expected, y: 200))
        }
    }

    func testPlacementUsesMeasuredContentWidth() {
        for width in [228.0, 259.0, 310.0, 328.0] {
            let measured = CGSize(width: width, height: 52)
            let origin = ToolbarLayout.origin(saved: nil, screens: [main], preferred: main, size: measured)
            XCTAssertEqual(origin.x + width / 2, main.midX)
            let right = main.maxX - width
            XCTAssertEqual(ToolbarLayout.origin(saved: [right, 200], screens: [main], preferred: main, size: measured),
                           CGPoint(x: right, y: 200))
        }
    }
}
