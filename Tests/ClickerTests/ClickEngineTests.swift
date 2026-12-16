import XCTest
import ClickerCore
@testable import Clicker

final class ClickEngineTests: XCTestCase {
    @MainActor
    func testParameterSavePreservesDraggedPosition() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        var edited = engine.plan.points[0]
        edited.hold = 25
        engine.movePoint(edited.id, to: CGPoint(x: 230, y: 450))
        engine.updatePoint(edited)
        XCTAssertEqual(engine.plan.points[0].x, 230)
        XCTAssertEqual(engine.plan.points[0].y, 450)
        XCTAssertEqual(engine.plan.points[0].hold, 25)
        let restored = ClickEngine(defaults: defaults)
        XCTAssertEqual(restored.plan, engine.plan)
    }

    @MainActor
    func testInvalidParameterEditDoesNotReplaceValidPlan() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        let original = engine.plan
        var edited = original.points[0]
        edited.hold = 0
        engine.updatePoint(edited)
        XCTAssertEqual(engine.plan, original)
        engine.deletePoint()
        XCTAssertEqual(engine.plan.points.count, 1)
    }
    @MainActor
    func testPausePreservesCountsAndStopResetsSession() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        engine.running = true
        engine.completedClicks = 8
        engine.completedCycles = 2
        engine.pause()
        XCTAssertFalse(engine.running)
        XCTAssertTrue(engine.paused)
        XCTAssertEqual(engine.completedClicks, 8)
        XCTAssertEqual(engine.completedCycles, 2)
        engine.stop()
        XCTAssertFalse(engine.paused)
        XCTAssertEqual(engine.completedClicks, 0)
        XCTAssertEqual(engine.completedCycles, 0)
    }

    @MainActor
    func testVisibilityIconDescribesTheNextAction() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        XCTAssertTrue(engine.targetsVisible)
        XCTAssertEqual(engine.visibilitySymbol, "eye.slash")
        engine.targetsVisible = false
        XCTAssertEqual(engine.visibilitySymbol, "eye")
    }


    @MainActor
    func testFiftyDistinctPositionsAndFollowIsolation() async throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        engine.plan.points = []
        for _ in 0..<50 {
            let pos = try XCTUnwrap(engine.freePosition(in: CGRect(x: -1024, y: 0, width: 1024, height: 768)))
            XCTAssertFalse(engine.plan.points.contains { hypot($0.x - pos.x, $0.y - pos.y) < 64 })
            engine.plan.points.append(ClickPoint(x: pos.x, y: pos.y))
        }
        let fixed = engine.plan
        engine.followsPointer = true
        XCTAssertEqual(engine.executionPlan.points.count, 1)
        engine.followsPointer = false
        XCTAssertEqual(engine.executionPlan, fixed)
    }

    @MainActor
    func testBlockedClickPausesWithoutCounting() async {
        let engine = ClickEngine()
        engine.running = true
        engine.completedClicks = 4
        XCTAssertTrue(engine.checkObstruction(true))
        XCTAssertTrue(engine.paused)
        XCTAssertFalse(engine.running)
        XCTAssertEqual(engine.completedClicks, 4)
        XCTAssertNotNil(engine.message)
    }

    @MainActor
    func testShortcutConflictAndPersistence() async throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        let key = Shortcut(modifier: "⌥⌘", key: "K")
        engine.registerKey = { _, _ in false }
        engine.changeKey(key, capture: false)
        XCTAssertEqual(engine.runKey, .run)
        engine.registerKey = { _, _ in true }
        engine.changeKey(key, capture: false)
        engine.changeKey(key, capture: true)
        XCTAssertEqual(engine.captureKey, .capture)
        XCTAssertEqual(ClickEngine(defaults: defaults).runKey, key)
    }
}
