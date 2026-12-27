import XCTest
import ClickerCore
@testable import Clicker

final class PointDraftTests: XCTestCase {
    func testInvalidRepetitionsKeepLastValueAndBlockBothSavePaths() {
        let draft = PointDraft(ClickPoint(x: 0, y: 0))
        for text in ["", "0", "1.5", "abc", "100001", "1²", "1,000", String(repeating: "9", count: 30)] {
            draft.repetitionText = text
            XCTAssertFalse(draft.canSave)
            XCTAssertTrue(draft.hasChanges)
            XCTAssertEqual(draft.point.repetitions, 1)
        }
        draft.repetitionText = "١٢"
        XCTAssertEqual(draft.point.repetitions, 12)
        draft.repetitionText = "100000"
        XCTAssertTrue(draft.canSave)
        XCTAssertEqual(draft.point.repetitions, 100000)
        draft.repetitionText = "1"
        XCTAssertTrue(draft.canSave)
        XCTAssertFalse(draft.hasChanges)
    }

    func testEditorRejectsInvalidDraftWithoutLosingLastValidValue() {
        let draft = PointDraft(ClickPoint(x: 0, y: 0))
        draft.point.inheritsDefaults = false
        let decimal = Locale.current.decimalSeparator ?? "."
        draft.edit(.delay, text: "3600000")
        XCTAssertTrue(draft.canSave)
        for text in ["", "-1", "3600001", "1" + decimal + "234", "abc"] {
            draft.edit(.delay, text: text)
            XCTAssertFalse(draft.canSave)
            XCTAssertEqual(draft.point.delay, 3600000)
            XCTAssertEqual(draft.inputs[.delay], text)
        }
        draft.edit(.delay, text: "3" + decimal + "45")
        XCTAssertEqual(draft.point.delay, 3.45)
        draft.edit(.radius, text: "501")
        XCTAssertFalse(draft.canSave)
        draft.point.inheritsDefaults = true
        XCTAssertTrue(draft.canSave)
        draft.edit(.randomDelay, text: "60001")
        XCTAssertFalse(draft.canSave)
        draft.edit(.randomDelay, text: "0")
        XCTAssertTrue(draft.canSave)
    }
}
