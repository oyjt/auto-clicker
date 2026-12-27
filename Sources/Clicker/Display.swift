import AppKit
import ClickerCore

struct Display: Codable, Equatable {
    let id: String
    let frame: CGRect

    static var connected: [Display] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else { return nil }
            return Display(id: CFUUIDCreateString(nil, uuid) as String, frame: screen.frame)
        }
    }

    func matches(_ point: ClickPoint) -> Bool {
        frame.contains(CGPoint(x: point.x, y: point.y)) &&
            point.displayID == id && point.displayFrame == frame
    }
}

extension ClickEngine {
    func unavailable(_ point: ClickPoint) -> Bool {
        !displays.contains { $0.matches(point) }
    }

    func bindDisplay(_ point: inout ClickPoint) -> Bool {
        guard let screen = displays.first(where: { $0.frame.contains(CGPoint(x: point.x, y: point.y)) }) else { return false }
        point.displayID = screen.id
        point.displayFrame = screen.frame
        return true
    }

    func canConfirm(_ point: ClickPoint) -> Bool {
        point.displayID == nil && displays.contains { $0.frame.contains(CGPoint(x: point.x, y: point.y)) }
    }

    func relocate(_ id: UUID) {
        guard !running, overlays?.finishEditing() != false,
              let frame = NSScreen.main?.visibleFrame else { return }
        guard let pos = freePosition(in: frame) else {
            message = t("当前屏幕没有空闲位置。", "No free space on this display.")
            return
        }
        movePoint(id, to: pos)
        overlays?.refresh()
    }
}
