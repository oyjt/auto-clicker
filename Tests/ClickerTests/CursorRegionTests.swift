import ClickerCore
import SwiftUI
import XCTest
@testable import Clicker

final class CursorRegionTests: XCTestCase {
    @MainActor private func regions(_ view: NSView) -> [CursorRegion.Region] {
        if let region = view as? CursorRegion.Region { return [region] }
        return view.subviews.flatMap { regions($0) }
    }

    @MainActor func testButtonTracksVisibleCursorAreaWithoutInterceptingClicks() throws {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: Button("Test") {}.buttonStyle(HoverButtonStyle()).padding(20))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 180, height: 80),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let region = try XCTUnwrap(regions(host).first)
        XCTAssertFalse(region.visibleRect.isEmpty)
        XCTAssertNil(region.hitTest(.zero))
        XCTAssertTrue(region.cursor === NSCursor.pointingHand)
        region.updateTrackingAreas()
        let area = try XCTUnwrap(region.trackingAreas.first { $0.options.contains(.cursorUpdate) })
        XCTAssertEqual(area.rect, region.bounds.intersection(region.visibleRect))
        XCTAssertTrue(area.options.contains([.mouseEnteredAndExited, .mouseMoved]))
        // Call the handlers directly without posting events to other applications.
        let event = try XCTUnwrap(NSEvent.otherEvent(with: .applicationDefined, location: .zero,
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0))
        let original = NSCursor.current
        defer { original.set() }
        region.mouseEntered(with: event)
        XCTAssertEqual(NSCursor.current, .pointingHand)
        NSCursor.arrow.set()
        region.mouseMoved(with: event)
        XCTAssertEqual(NSCursor.current, .pointingHand)
        region.mouseExited(with: event)
        XCTAssertEqual(NSCursor.current, .arrow)
        region.cursorUpdate(with: event)
        region.cursor = nil
        XCTAssertEqual(NSCursor.current, .arrow)
        XCTAssertFalse(region.trackingAreas.contains { $0.options.contains(.cursorUpdate) })
    }

    @MainActor func testCustomButtonCursorsRespectDisabledState() {
        _ = NSApplication.shared
        for variant in [ClickButtonStyle.Variant.primary, .outline, .ghost, .segment, .link] {
            let host = NSHostingView(rootView: HStack {
                Button("Enabled") {}.buttonStyle(ClickButtonStyle(variant))
                Button("Disabled") {}.buttonStyle(ClickButtonStyle(variant)).disabled(true)
            })
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 60),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let overlays = regions(host)
            XCTAssertEqual(overlays.count, 2)
            XCTAssertEqual(overlays.compactMap(\.cursor), [.pointingHand])
        }
    }

    @MainActor func testIndicatorMovesAndWidensForCustomSpeed() throws {
        _ = NSApplication.shared
        for selection in [1, 0] {
            let segments = SlidingSegments(options: [1, 0], selection: selection, height: 28,
                                           select: { _ in }) { rate in
                Color.clear.frame(width: rate == 0 ? 50 : 24, height: 12)
            }
            let host = NSHostingView(rootView: segments)
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .aqua)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let scale = bitmap.pixelsWide / 112
            let samples = try [10, 50, 100].map { x in
                try XCTUnwrap(bitmap.colorAt(x: x * scale, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB)).redComponent
            }
            XCTAssertEqual(samples.map { $0 > 0.98 }, [selection == 1, selection == 0, selection == 0], "\(samples)")
        }
    }

    @MainActor func testSpeedSegmentsRespectDisabledRatesAndCustomWidth() {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: SlidingSegments(options: [1, 20, 0], selection: 1, height: 28,
            enabled: { $0 != 20 }, select: { _ in }) { rate in
                Text(rate == 0 ? "Custom" : String(rate)).frame(width: rate == 0 ? 50 : 24)
            })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let active = regions(host).filter { $0.cursor === NSCursor.pointingHand }
        XCTAssertEqual(active.map { $0.bounds.width }.sorted(), [40, 66])
    }

    @MainActor func testTargetActionsShareCursorSizeAndSpacing() throws {
        _ = NSApplication.shared
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.plan.points.append(ClickPoint(x: 60, y: 80))
        let host = NSHostingView(rootView: TargetListView(engine: engine))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 600, height: 300),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let grips = regions(host).filter { $0.cursor === NSCursor.openHand }
        XCTAssertEqual(grips.count, 2)
        for grip in grips {
            let y = grip.convert(grip.bounds, to: host).midY
            let actions = regions(host).filter { $0.cursor === NSCursor.pointingHand }
                .map { $0.convert($0.bounds, to: host) }
                .filter { $0.minY <= y && y <= $0.maxY }
                .sorted { $0.minX > $1.minX }.prefix(3)
            XCTAssertEqual(actions.count, 3)
            for action in actions {
                XCTAssertEqual(action.size, CGSize(width: 28, height: 28))
            }
            for (right, left) in zip(actions, actions.dropFirst()) {
                XCTAssertEqual(right.minX - left.maxX, 6, accuracy: 0.5)
            }
        }
    }

    @MainActor func testTargetHoverBackgroundReachesAllFourEdges() throws {
        _ = NSApplication.shared
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        engine.plan.points.append(ClickPoint(x: 60, y: 80))
        let actions = TargetListView(engine: engine)
            .targetActions(engine.plan.points[0], number: 1, hovered: true)
            .padding(2)
        let image = try XCTUnwrap(ImageRenderer(content: actions).cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        // Three 28 pt buttons, two 6 pt gaps and 2 pt padding on each side.
        guard image.width == 100, image.height == 32 else {
            return XCTFail("Unexpected action strip size: \(image.width) × \(image.height)")
        }
        for (offset, symbol) in [(0, "Edit"), (34, "Delete"), (68, "More")] {
            // Sample the middle of each straight edge, away from the symbol and rounded corners.
            for (edge, outside) in [(2, 1), (29, 30)] {
                for (x, y, expected) in [(edge, 16, true), (16, edge, true),
                                         (outside, 16, false), (16, outside, false)] {
                    let pixel = try XCTUnwrap(bitmap.colorAt(x: offset + x, y: y))
                    XCTAssertEqual(pixel.alphaComponent > 0.03, expected, "\(symbol) at (\(x), \(y))")
                }
            }
        }
    }

    @MainActor func testClippingAndCursorHandoff() throws {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 50),
                              styleMask: .borderless, backing: .buffered, defer: false)
        let clip = NSClipView(frame: window.contentLayoutRect)
        window.contentView = clip
        let document = NSView(frame: CGRect(x: 0, y: 0, width: 300, height: 50))
        clip.documentView = document
        let first = CursorRegion.Region(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        let second = CursorRegion.Region(frame: CGRect(x: 50, y: 0, width: 50, height: 50))
        for region in [first, second] {
            document.addSubview(region)
            region.cursor = .pointingHand
        }
        let original = NSCursor.current
        defer { original.set() }
        let event = try XCTUnwrap(NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: 25, y: 25),
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
            eventNumber: 1, clickCount: 0, pressure: 0))
        // Offscreen windows don't synthesize tracking events. Dispatch to the registered owner.
        let tracking = try XCTUnwrap(first.trackingAreas.first { $0.options.contains(.mouseMoved) })
        let owner = try XCTUnwrap(tracking.owner as? NSResponder)
        NSCursor.arrow.set()
        XCTAssertTrue(NSApp.sendAction(#selector(NSResponder.mouseMoved(with:)), to: owner, from: event))
        XCTAssertEqual(NSCursor.current, .pointingHand)
        NSCursor.iBeam.set()
        first.mouseExited(with: event)
        XCTAssertEqual(NSCursor.current, .iBeam)
        first.mouseEntered(with: event)
        second.mouseEntered(with: event)
        first.mouseExited(with: event)
        XCTAssertEqual(NSCursor.current, .pointingHand)
        second.removeFromSuperview()
        XCTAssertEqual(NSCursor.current, .arrow)
        clip.scroll(to: CGPoint(x: 25, y: 0))
        first.updateTrackingAreas()
        let area = try XCTUnwrap(first.trackingAreas.first { $0.options.contains(.cursorUpdate) })
        XCTAssertEqual(area.rect, CGRect(x: 25, y: 0, width: 25, height: 50))
        first.mouseEntered(with: event)
        clip.scroll(to: CGPoint(x: 50, y: 0))
        first.updateTrackingAreas()
        XCTAssertFalse(first.trackingAreas.contains { $0.options.contains(.cursorUpdate) })
        XCTAssertEqual(NSCursor.current, .arrow)
    }

    @MainActor func testSelectionButtonsRenderHoverAndPressWithoutChangingSelection() throws {
        _ = NSApplication.shared
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: defaults, monitorPermissions: false)
        let view = AreaView(size: CGSize(width: 520, height: 370), engine: engine)
        let window = NSWindow(contentRect: view.bounds, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        let selection = CGRect(x: 50, y: 100, width: 300, height: 140)
        view.selection = selection
        let buttons = view.subviews.flatMap(\.subviews).compactMap { $0 as? AreaActionButton }
        XCTAssertEqual(buttons.count, 2)
        let event = try XCTUnwrap(NSEvent.otherEvent(with: .applicationDefined, location: .zero,
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0))
        let original = NSCursor.current
        defer { original.set() }
        for button in buttons {
            func snapshot() throws -> Data {
                let rep = try XCTUnwrap(button.bitmapImageRepForCachingDisplay(in: button.bounds))
                button.cacheDisplay(in: button.bounds, to: rep)
                return try XCTUnwrap(rep.representation(using: .png, properties: [:]))
            }
            button.updateTrackingAreas()
            let tracking = try XCTUnwrap(button.trackingAreas.first { $0.options.contains(.cursorUpdate) && $0.owner === button })
            XCTAssertTrue(tracking.options.contains(.mouseEnteredAndExited))
            let idle = try snapshot()
            button.mouseEntered(with: event)
            XCTAssertEqual(NSCursor.current, .pointingHand)
            let hover = try snapshot()
            XCTAssertNotEqual(idle, hover)
            button.highlight(true)
            XCTAssertNotEqual(try snapshot(), hover)
            button.highlight(false)
            button.mouseExited(with: event)
            XCTAssertEqual(try snapshot(), idle)
            XCTAssertEqual(view.selection, selection)
        }
    }
}
