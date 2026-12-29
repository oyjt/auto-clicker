import XCTest
@testable import Clicker

final class AppReleaseTests: XCTestCase {
    func testLatestRelease() throws {
        let release = try JSONDecoder().decode(AppRelease.self, from: Data("""
        {"tag_name":"v1.10.0","assets":[{"name":"AutoClicker-1.10.0-universal.dmg","state":"uploaded"}]}
        """.utf8))
        XCTAssertEqual(try release.status(current: "1.9.0"), .available("1.10.0"))
        XCTAssertEqual(try release.status(current: "1.10.0"), .current)
        XCTAssertEqual(try release.status(current: "2.0.0"), .current)
        XCTAssertEqual(try AppRelease(tag_name: "v2.0.0", assets: []).status(current: "1.9.0"), .preparing)
        XCTAssertThrowsError(try AppRelease(tag_name: "v2.0.0-beta", assets: []).status(current: "1.9.0"))
    }
}
