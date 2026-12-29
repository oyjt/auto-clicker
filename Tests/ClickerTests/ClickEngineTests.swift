import XCTest
import ClickerCore
@testable import Clicker

final class ClickEngineTests: XCTestCase {
    func testAreaHandlesAndMovementStayOnDisplay() {
        let bounds = CGRect(x: 0, y: 0, width: 500, height: 300)
        let area = CGRect(x: 100, y: 80, width: 200, height: 120)
        for x in [100, 200, 300] {
            for y in [80, 140, 200] {
                let drag = AreaDrag(at: CGPoint(x: x, y: y), selection: area)
                let result = drag.rect(to: CGPoint(x: x + 12, y: y + 16), in: bounds)
                let move = x == 200 && y == 140
                XCTAssertEqual(result.minX, x == 100 || move ? 112 : 100)
                XCTAssertEqual(result.maxX, x == 300 || move ? 312 : 300)
                XCTAssertEqual(result.minY, y == 80 || move ? 96 : 80)
                XCTAssertEqual(result.maxY, y == 200 || move ? 216 : 200)
            }
        }
        let move = AreaDrag(at: CGPoint(x: 200, y: 140), selection: area)
        XCTAssertEqual(move.rect(to: CGPoint(x: -50, y: 600), in: bounds),
                       CGRect(x: 0, y: 180, width: 200, height: 120))
        let resize = AreaDrag(at: area.origin, selection: area)
        XCTAssertEqual(resize.rect(to: CGPoint(x: 600, y: 400), in: bounds).size, CGSize(width: 4, height: 4))
    }

    @MainActor
    func testSelectionOnlyAppliesOnConfirmation() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        let view = AreaView(size: CGSize(width: 800, height: 600), engine: engine)
        let previous = CGRect(x: 0, y: 0, width: 80, height: 60)
        var saved = previous
        var callbacks = 0
        view.done = { rect in
            callbacks += 1
            if let rect { saved = rect }
        }
        view.selection = CGRect(x: 150, y: 200, width: 300, height: 120)
        XCTAssertEqual(callbacks, 0)
        view.cancel()
        XCTAssertEqual(callbacks, 1)
        XCTAssertEqual(saved, previous)
        view.confirm()
        XCTAssertEqual(callbacks, 2)
        XCTAssertEqual(saved, view.selection)
    }

    @MainActor
    func testPointerAreaAndCancellation() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        let screen = Display(id: "B", frame: CGRect(x: -900, y: 0, width: 900, height: 600))
        engine.followsPointer = true
        engine.pointerArea = PointerArea(display: screen, from: CGPoint(x: -50, y: 100), to: CGPoint(x: -950, y: 20))
        XCTAssertEqual(engine.pointerArea?.rect, CGRect(x: -900, y: 20, width: 850, height: 80))
        XCTAssertFalse(engine.areaEnabled)
        XCTAssertTrue(engine.permitsClick(at: .zero))
        engine.areaEnabled = true
        XCTAssertFalse(engine.permitsClick(at: .zero))
        engine.areaEnabled = false
        XCTAssertTrue(engine.permitsClick(at: .zero))
        XCTAssertNotNil(engine.pointerArea)
        engine.areaEnabled = true
        XCTAssertTrue(engine.permitsClick(at: CGPoint(x: -200, y: 40)))
        XCTAssertEqual(ClickEngine(defaults: defaults, monitorPermissions: false).pointerArea, engine.pointerArea)
        let oversized = CGRect(x: 0, y: 0, width: 1e25, height: 100)
        let invalid = PointerArea(display: Display(id: "B", frame: oversized), from: .zero,
                                  to: CGPoint(x: oversized.maxX, y: oversized.maxY))
        defaults.set(try JSONEncoder().encode(XCTUnwrap(invalid)), forKey: "pointerArea")
        let restored = ClickEngine(defaults: defaults, monitorPermissions: false)
        XCTAssertNil(restored.pointerArea)
        XCTAssertFalse(restored.permitsClick(at: CGPoint(x: 20, y: 20)))
        defaults.set(Data([0]), forKey: "pointerArea")
        let damaged = ClickEngine(defaults: defaults, monitorPermissions: false)
        XCTAssertFalse(damaged.permitsClick(at: .zero))
        engine.phase = .countdown(2)
        engine.toggleRunning()
        XCTAssertFalse(engine.paused || engine.running)
        engine.phase = .clicking
        engine.completedClicks = 5
        engine.handleRunKey(pressed: true)
        XCTAssertFalse(engine.paused || engine.running)
        XCTAssertEqual(engine.completedClicks, 0)
        engine.followsPointer = false
        XCTAssertTrue(engine.permitsClick(at: .zero))
    }

    @MainActor
    func testParameterSavePreservesDraggedPosition() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        engine.displays = [Display(id: "A", frame: CGRect(x: 0, y: 0, width: 1440, height: 900))]
        var edited = engine.plan.points[0]
        edited.inheritsDefaults = false
        edited.hold = 25
        engine.movePoint(edited.id, to: CGPoint(x: 230, y: 450))
        engine.updatePoint(edited)
        XCTAssertEqual(engine.plan.points[0].x, 230)
        XCTAssertEqual(engine.plan.points[0].y, 450)
        XCTAssertEqual(engine.plan.points[0].hold, 25)
        let restored = ClickEngine(defaults: defaults)
        XCTAssertEqual(restored.plan, engine.plan)
        XCTAssertEqual(restored.executionPlan.points.first?.hold, 25)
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
        engine.plan.defaultDelay = 0
        engine.addPoint(at: CGPoint(x: 100, y: 100))
        XCTAssertEqual(engine.plan.points, original.points)
        engine.deletePoint()
        XCTAssertEqual(engine.plan.points.count, 1)
    }
    @MainActor
    func testPausePreservesCountsAndStopResetsSession() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        engine.phase = .clicking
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
        engine.phase = .clicking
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
        engine.runKeyAvailable = false
        XCTAssertFalse(engine.changeKey(.run, capture: false))
        XCTAssertFalse(engine.runKeyAvailable)
        XCTAssertEqual(engine.runKey, .run)
        engine.registerKey = { _, _ in true }
        XCTAssertTrue(engine.changeKey(.run, capture: false))
        XCTAssertTrue(engine.runKeyAvailable)
        engine.changeKey(key, capture: false)
        engine.changeKey(key, capture: true)
        XCTAssertEqual(engine.captureKey, .capture)
        XCTAssertEqual(ClickEngine(defaults: defaults).runKey, key)
    }
}

extension ClickEngineTests {
    @MainActor
    func testSpeedAndBulkDefaults() async throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults)
        XCTAssertEqual(engine.delay(for: 20), 40)
        engine.plan.defaultHold = 39.99
        engine.plan.defaultDelay = 10.01
        XCTAssertTrue(engine.matchesRate(20))
        engine.plan.defaultDelay = 10.02
        XCTAssertFalse(engine.matchesRate(20))
        engine.plan.defaultHold = 100
        XCTAssertFalse(engine.matchesRate(10))
        XCTAssertNil(engine.delay(for: 10))
        engine.plan.defaultDelay = 900
        engine.plan.cycles = 12
        XCTAssertEqual(ClickEngine(defaults: defaults).plan, engine.plan)
        XCTAssertEqual(engine.plan.points[0].hold, 10)
        engine.commitField = { [weak engine] in engine?.plan.defaultDelay = 800 }
        engine.applyDefaults()
        XCTAssertEqual(engine.executionPlan.points[0].hold, 100)
        XCTAssertEqual(engine.executionPlan.points[0].delay, 800)
        engine.plan.points[0].inheritsDefaults = false
        XCTAssertEqual(engine.executionPlan.points[0].hold, 10)
        XCTAssertEqual(engine.executionPlan.points[0].delay, 50)
    }

    func testShortcutRecording() {
        XCTAssertEqual(Shortcut.recorded(code: 49, flags: [.control, .option]), .run)
        XCTAssertEqual(Shortcut.recorded(code: 0, flags: [.control, .option]), .capture)
        XCTAssertNil(Shortcut.recorded(code: 10, flags: [.control, .option]))
        XCTAssertNil(Shortcut.recorded(code: 53, flags: [.control, .option]))
        XCTAssertNil(Shortcut.recorded(code: 0, flags: []))
    }

    @MainActor
    func testPauseClearsCountdownWithoutResettingActions() async {
        let engine = ClickEngine()
        engine.phase = .countdown(2)
        engine.completedClicks = 7
        engine.pause()
        XCTAssertEqual(engine.countdown, 0)
        XCTAssertEqual(engine.completedClicks, 7)
        engine.stop()
        XCTAssertEqual(engine.elapsed, 0)
        XCTAssertEqual(engine.completedClicks, 0)
    }
}

extension ClickEngineTests {
    @MainActor
    func testCustomAndLinkedTargetsKeepTheirSettingsAcrossEdits() throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.displays = [Display(id: "A", frame: CGRect(x: 0, y: 0, width: 1440, height: 900))]
        var custom = engine.plan.points[0]
        XCTAssertTrue(custom.inheritsDefaults)
        XCTAssertFalse(custom.disabled)
        custom.inheritsDefaults = false
        engine.updatePoint(custom)
        let first = custom.id
        engine.addPoint(at: CGPoint(x: 220, y: 250))
        let second = engine.plan.points[1].id
        engine.plan.defaultDelay = 700
        XCTAssertEqual(engine.executionPlan.points.map(\.delay), [50, 700])
        engine.reorder(second, before: first)
        engine.togglePoint(first)
        XCTAssertEqual(engine.executionPlan.points.map(\.id), [second])
        engine.deletePoint(second)
        XCTAssertFalse(engine.hasTargets)
        engine.undoDelete(on: [CGRect(x: 0, y: 0, width: 1440, height: 900)])
        XCTAssertEqual(engine.selection, second)
        XCTAssertEqual(engine.plan.points.map(\.id), [second, first])
        let restored = ClickEngine(defaults: defaults, monitorPermissions: false)
        XCTAssertEqual(restored.executionPlan.points.map(\.delay), [700])
        restored.togglePoint(second)
        restored.followsPointer = true
        XCTAssertTrue(restored.hasTargets)
        XCTAssertEqual(restored.executionPlan.points.count, 1)
    }

    @MainActor
    func testUndoRetainsHistoryWhenBlockedAndMovesConflictingTarget() throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.displays = [Display(id: "A", frame: CGRect(x: 0, y: 0, width: 1440, height: 900))]
        let location = CGPoint(x: 200, y: 200)
        engine.plan.points = [ClickPoint(x: 400, y: 400)]
        engine.addPoint(at: location)
        let id = try XCTUnwrap(engine.selection)
        engine.deletePoint(id)
        engine.addPoint(at: location)
        engine.undoDelete(on: [])
        XCTAssertTrue(engine.canUndoDelete)
        XCTAssertEqual(engine.plan.points.count, 2)
        engine.undoDelete(on: [CGRect(x: 0, y: 0, width: 800, height: 600)])
        let restored = try XCTUnwrap(engine.plan.points.first { $0.id == id })
        XCTAssertNotEqual(CGPoint(x: restored.x, y: restored.y), location)
        XCTAssertFalse(engine.canUndoDelete)
    }

    @MainActor
    func testDisplayBindingAndTimerPersist() throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.plan.duration = 60
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        engine.displays = [Display(id: "A", frame: frame)]
        engine.plan.points = [ClickPoint(x: 60, y: 80)]
        let id = engine.plan.points[0].id
        XCTAssertTrue(engine.unavailable(engine.plan.points[0]))
        engine.movePoint(id, to: CGPoint(x: 60, y: 80))
        let saved = engine.plan
        let restored = ClickEngine(defaults: defaults, monitorPermissions: false)
        XCTAssertEqual(restored.remaining, 60)
        restored.displays = [Display(id: "B", frame: frame)]
        XCTAssertTrue(restored.unavailable(restored.plan.points[0]))
        XCTAssertEqual(saved, restored.plan)
        restored.displays = [Display(id: "A", frame: frame)]
        XCTAssertFalse(restored.unavailable(restored.plan.points[0]))
        restored.movePoint(id, to: CGPoint(x: -90, y: 80))
        XCTAssertEqual(restored.plan, saved)
        restored.setStopCondition(.cycles)
        XCTAssertNil(restored.plan.duration)
        restored.setStopCondition(.duration)
        XCTAssertEqual(restored.plan.duration, 60)
    }

    @MainActor
    func testUnreadablePlanRequiresExplicitRecovery() throws {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let data = Data("invalid".utf8)
        defaults.set(data, forKey: "clicker.plan.v2")
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.plan.defaultDelay = 900
        XCTAssertTrue(engine.needsRecovery)
        XCTAssertEqual(defaults.data(forKey: "clicker.plan.v2"), data)
        engine.confirmRecovery()
        XCTAssertEqual(defaults.data(forKey: "clicker.plan.v2.backup"), data)
        XCTAssertEqual(ClickEngine(defaults: defaults, monitorPermissions: false).plan.defaultDelay, 900)
    }

    @MainActor
    func testFailedShortcutCheckKeepsPausedProgress() {
        let engine = ClickEngine(monitorPermissions: false)
        engine.phase = .paused
        engine.completedClicks = 500
        engine.runKeyAvailable = false
        XCTAssertFalse(engine.prepareSafeguards())
        XCTAssertTrue(engine.stopKeysFailed)
        engine.registerKey = { _, _ in false }
        engine.retryStopKeys()
        XCTAssertTrue(engine.stopKeysFailed)
        engine.setEscapeEnabled = { [weak engine] enabled in engine?.globalEscapeAvailable = enabled }
        engine.retryStopKeys()
        XCTAssertFalse(engine.globalEscapeAvailable)
        XCTAssertFalse(engine.stopKeysFailed)
        engine.setEscapeEnabled = nil
        XCTAssertFalse(engine.prepareSafeguards())
        engine.registerKey = { _, _ in true }
        engine.retryStopKeys()
        XCTAssertTrue(engine.runKeyAvailable)
        XCTAssertFalse(engine.stopKeysFailed)
        XCTAssertTrue(engine.paused)
        XCTAssertEqual(engine.completedClicks, 500)
    }

    @MainActor
    func testFinishedTimerShowsElapsedInsteadOfRemaining() {
        let suite = "ClickerTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.plan.duration = 300
        engine.phase = .paused
        XCTAssertEqual(engine.clockText, "00:05:00")
        engine.phase = .finished
        XCTAssertEqual(engine.clockText, "00:00:00")
    }
}

extension ClickEngineTests {
    @MainActor
    func testInvalidDefaultsBlockStartingUntilAllActiveFieldsAreFixed() throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.setStopCondition(.duration)
        engine.invalidInputs = [.delay: "0", .radius: "-1", .duration: "0"]
        let saved = engine.plan
        let warning = engine.t("请修正或还原默认点击参数中的无效数值。", "Correct or restore invalid values in default click settings.")
        engine.start()
        XCTAssertEqual(engine.message, warning)
        XCTAssertFalse(engine.running)
        XCTAssertEqual(engine.plan, saved)

        engine.message = nil
        engine.phase = .paused
        engine.completedClicks = 7
        engine.toggleRunning()
        XCTAssertEqual(engine.message, warning)
        XCTAssertTrue(engine.paused)
        XCTAssertEqual(engine.completedClicks, 7)
        engine.setStopCondition(.continuous)
        XCTAssertNil(engine.invalidInputs[.duration])
        engine.followsPointer = true
        XCTAssertEqual(engine.invalidInputs, [.delay: "0"])
        XCTAssertFalse(engine.canToggleRun)
        engine.invalidInputs[.delay] = nil
        XCTAssertTrue(engine.canToggleRun)
    }

    @MainActor
    func testMoveTargetOneStepAndPreserveSelection() throws {
        let suite = "ClickerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        let points = (1...3).map { ClickPoint(x: Double($0), y: 100) }
        engine.plan.points = points
        let id = points[1].id
        engine.moveTarget(id, up: true)
        engine.moveTarget(id, up: true)
        XCTAssertEqual(engine.plan.points, [points[1], points[0], points[2]])
        engine.moveTarget(id, up: false)
        engine.moveTarget(id, up: false)
        engine.moveTarget(id, up: false)
        XCTAssertEqual(engine.plan.points, [points[0], points[2], points[1]])
        XCTAssertEqual(engine.selection, id)
    }
}
