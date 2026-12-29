import XCTest
@testable import Clicker

final class AppReleaseTests: XCTestCase {
    func testLatestRelease() throws {
        let release = try JSONDecoder().decode(AppRelease.self, from: Data("""
        {"tag_name":"v1.10.0","assets":[{"name":"AutoClicker-1.10.0-universal.dmg","state":"uploaded"}]}
        """.utf8))
        let update = try release.status(current: "1.9.0")
        XCTAssertEqual(update, .available("1.10.0"))
        XCTAssertEqual(update.downloadURL?.absoluteString, "https://github.com/oyjt/auto-clicker/releases/download/v1.10.0/AutoClicker-1.10.0-universal.dmg")
        XCTAssertNil(try release.status(current: "1.10.0").downloadURL)
        XCTAssertNil(try AppRelease(tag_name: "v1.10.1", assets: release.assets).status(current: "1.9.0").downloadURL)
        XCTAssertEqual(try release.status(current: "1.10.0"), .current)
        XCTAssertEqual(try release.status(current: "2.0.0"), .current)
        XCTAssertEqual(try AppRelease(tag_name: "v2.0.0", assets: []).status(current: "1.9.0"), .preparing)
        XCTAssertThrowsError(try AppRelease(tag_name: "v2.0.0-beta", assets: []).status(current: "1.9.0"))
    }
    @MainActor
    func testAutomaticCheckIsQuietAndManualCheckBypassesCache() async {
        let updates = UpdateCheck(version: "1.10.1")
        await updates.check(manual: false) { _ in .current }
        XCTAssertEqual(updates.status, .idle)
        await updates.check(manual: false) { _ in XCTFail("Unexpected repeat request"); return .current }
        await updates.check(manual: true) { _ in .available("1.10.2") }
        XCTAssertEqual(updates.status, .available("1.10.2"))
        let offline = UpdateCheck()
        await offline.check(manual: false) { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(offline.status, .idle)
        await offline.check(manual: false) { _ in .available("1.10.2") }
        XCTAssertEqual(offline.status, .available("1.10.2"))
        await offline.check(manual: true) { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(offline.status, .failed)
        await offline.check(manual: false) { _ in .available("1.10.3") }
        XCTAssertEqual(offline.status, .available("1.10.3"))
    }

    @MainActor
    func testRefreshIconOnlySpinsDuringAnActiveCheck() async {
        let updates = UpdateCheck()
        for result in [AppRelease.Status.current, .current, .preparing, .failed, .available("1.10.3")] {
            await updates.check(manual: true) { _ in
                XCTAssertTrue(updates.status.spinsIcon(reduceMotion: false))
                XCTAssertFalse(updates.status.spinsIcon(reduceMotion: true))
                await updates.check(manual: true) { _ in XCTFail("Concurrent check"); return .current }
                if result == .failed { throw URLError(.timedOut) }
                return result
            }
            XCTAssertEqual(updates.status, result)
            XCTAssertFalse(updates.status.spinsIcon(reduceMotion: false))
        }
    }

    func testOfflineUpgradeHistory() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("CHANGELOG.md")
        func launch(_ version: String, existing: Bool = true) -> Upgrade? {
            Upgrade.onLaunch(current: version, hadSavedPlan: existing, english: false, defaults: defaults, changelog: file)
        }
        XCTAssertNil(launch("1.9.0", existing: false))
        let upgrade = try XCTUnwrap(launch("1.10.1"))
        XCTAssertEqual(upgrade.sections.map(\.version), ["1.10.1", "1.10.0"])
        XCTAssertTrue(upgrade.sections[0].changes[0].contains("安装窗口"))
        XCTAssertNil(launch("1.10.1"))
        XCTAssertNil(launch("1.9.0"))
        XCTAssertNil(launch("1.10.1"))
        defaults.removePersistentDomain(forName: suite)
        XCTAssertNil(launch("1.10.1"))
        XCTAssertEqual(launch("1.10.2")?.previous, "1.10.1")
        defaults.removePersistentDomain(forName: suite)
        let legacy = try XCTUnwrap(Upgrade.onLaunch(current: "1.10.2", hadSavedPlan: true, english: true,
                                                    defaults: defaults, changelog: file))
        XCTAssertNil(legacy.previous)
        XCTAssertEqual(legacy.sections.count, 1)
        XCTAssertTrue(legacy.sections[0].changes[0].contains("Added:"))
        XCTAssertNil(launch("1.10.2"))
    }

    func testMissingOrIncompleteChangelogCanBeRetried() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: file)
        }
        func launch(_ version: String) -> Upgrade? {
            Upgrade.onLaunch(current: version, hadSavedPlan: version != "1.10.0", english: true,
                             defaults: defaults, changelog: file)
        }
        XCTAssertNil(launch("1.10.0"))
        XCTAssertNil(launch("1.10.2"))
        let older = "\n## [1.10.1]\n### Changes\n- First"
        try ("# Log\n## [1.10.2]\n" + older).write(to: file, atomically: true, encoding: .utf8)
        XCTAssertNil(launch("1.10.2"))
        try ("# Log\n## [1.10.2]\n### Changes\n- Second" + older).write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(launch("1.10.2")?.sections.map(\.version), ["1.10.2", "1.10.1"])
        XCTAssertNil(launch("1.10.2"))
    }
}
