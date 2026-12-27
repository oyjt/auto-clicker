import AppKit

struct PointerArea: Codable, Equatable {
    let display: Display
    let rect: CGRect

    init?(display: Display, from start: CGPoint, to end: CGPoint) {
        let selection = CGRect(x: start.x, y: start.y, width: end.x - start.x,
                               height: end.y - start.y).standardized.intersection(display.frame)
        guard selection.width >= 4, selection.height >= 4 else { return nil }
        self.display = display
        rect = selection
    }
}

@MainActor
final class PointerOverlay {
    private var selectors: [NSPanel] = []
    private var outline: NSPanel?
    private var ripples: [NSPanel] = []
    var selecting: Bool { !selectors.isEmpty }

    func select(for engine: ClickEngine) {
        guard !engine.running, !selecting else { return }
        NSApp.activate(ignoringOtherApps: true)
        for display in Display.connected {
            let panel = SelectionPanel(contentRect: display.frame, styleMask: .borderless, backing: .buffered, defer: false)
            panel.level = .screenSaver
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let view = AreaView(size: display.frame.size, engine: engine)
            view.began = { [weak self, weak view] in
                for case let other as AreaView in self?.selectors.compactMap(\.contentView) ?? [] where other !== view {
                    other.selection = nil
                    other.window?.invalidateCursorRects(for: other)
                }
            }
            view.done = { [weak self, weak engine] rect in
                if let rect {
                    let global = rect.offsetBy(dx: display.frame.minX, dy: display.frame.minY)
                    guard let area = PointerArea(display: display, from: global.origin,
                                                 to: CGPoint(x: global.maxX, y: global.maxY)) else { return }
                    engine?.pointerArea = area
                    engine?.areaEnabled = true
                }
                self?.dismiss()
            }
            panel.contentView = view
            selectors.append(panel)
            panel.makeKeyAndOrderFront(nil)
        }
    }

    func dismiss() {
        selectors.forEach { $0.orderOut(nil) }
        selectors.removeAll()
    }

    private func overlay(_ rect: CGRect) -> NSPanel {
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView?.wantsLayer = true
        return panel
    }

    func show(_ rect: CGRect) {
        let panel = overlay(rect)
        panel.contentView?.layer?.borderWidth = 2
        panel.contentView?.layer?.borderColor = ClickerTheme.nsAccent.cgColor
        panel.orderFrontRegardless()
        outline = panel
    }

    func flash(at point: CGPoint) {
        // Keep each wave at its click location and bound the cost of rapid clicks.
        let panel: NSPanel
        if let idle = ripples.first(where: { !$0.isVisible }) {
            panel = idle
        } else {
            guard ripples.count < 6 else { return }
            panel = overlay(CGRect(x: 0, y: 0, width: 64, height: 64))
            ripples.append(panel)
        }
        panel.setFrameOrigin(CGPoint(x: point.x - 32, y: point.y - 32))
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = reduced ? 0.15 : 0.38
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let wave = CAShapeLayer()
        wave.frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        wave.fillColor = ClickerTheme.nsAccent.cgColor
        wave.opacity = 0
        let start = reduced ? 13.0 : 4.0
        wave.path = CGPath(ellipseIn: wave.bounds.insetBy(dx: 32 - start, dy: 32 - start), transform: nil)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.35
        fade.toValue = 0
        fade.duration = duration
        let group = CAAnimationGroup()
        group.animations = [fade]
        if !reduced {
            let spread = CABasicAnimation(keyPath: "path")
            spread.fromValue = wave.path
            spread.toValue = CGPath(ellipseIn: wave.bounds.insetBy(dx: 2, dy: 2), transform: nil)
            spread.duration = duration
            spread.timingFunction = CAMediaTimingFunction(name: .easeOut)
            group.animations?.append(spread)
        }
        group.duration = duration
        panel.contentView?.layer?.addSublayer(wave)
        wave.add(group, forKey: "ripple")
        CATransaction.commit()
        panel.orderFrontRegardless()
        Task {
            try? await Task.sleep(for: .milliseconds(reduced ? 160 : 390))
            panel.orderOut(nil)
            panel.contentView?.layer?.sublayers?.forEach { $0.removeFromSuperlayer() }
        }
    }

    func clear(completed: Bool) {
        if !completed {
            ripples.forEach { $0.orderOut(nil) }
            ripples.removeAll()
        }
        outline?.orderOut(nil)
        outline = nil
    }
}

private final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { (contentView as? AreaView)?.cancel() }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: cancelOperation(nil)
        case 36, 76: (contentView as? AreaView)?.confirm()
        default: super.keyDown(with: event)
        }
    }
}

struct AreaDrag {
    let start: CGPoint
    let original: CGRect?
    let horizontal: Int
    let vertical: Int

    init(at point: CGPoint, selection: CGRect?) {
        start = point
        guard let rect = selection, rect.insetBy(dx: -7, dy: -7).contains(point) else {
            original = nil
            horizontal = 0
            vertical = 0
            return
        }
        original = rect
        func edge(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> Int {
            let margin = min(7, (high - low) / 3)
            if value <= low + margin { return -1 }
            if value >= high - margin { return 1 }
            return 0
        }
        horizontal = edge(point.x, rect.minX, rect.maxX)
        vertical = edge(point.y, rect.minY, rect.maxY)
    }

    func rect(to point: CGPoint, in bounds: CGRect) -> CGRect {
        guard let original else {
            return CGRect(x: start.x, y: start.y, width: point.x - start.x,
                          height: point.y - start.y).standardized.intersection(bounds)
        }
        let dx = point.x - start.x, dy = point.y - start.y
        if horizontal == 0 && vertical == 0 {
            return CGRect(x: min(bounds.maxX - original.width, max(bounds.minX, original.minX + dx)),
                          y: min(bounds.maxY - original.height, max(bounds.minY, original.minY + dy)),
                          width: original.width, height: original.height)
        }
        var left = original.minX, right = original.maxX
        var bottom = original.minY, top = original.maxY
        if horizontal < 0 { left = max(bounds.minX, min(right - 4, left + dx)) }
        if horizontal > 0 { right = min(bounds.maxX, max(left + 4, right + dx)) }
        if vertical < 0 { bottom = max(bounds.minY, min(top - 4, bottom + dy)) }
        if vertical > 0 { top = min(bounds.maxY, max(bottom + 4, top + dy)) }
        return CGRect(x: left, y: bottom, width: right - left, height: top - bottom)
    }
}

// The selection panel uses AppKit controls above a crosshair cursor.
final class AreaActionButton: NSButton {
    private var hovered = false { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseEnteredAndExited, .cursorUpdate], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func cursorUpdate(with event: NSEvent) {
        if isEnabled { NSCursor.pointingHand.set() }
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        cursorUpdate(with: event)
    }

    override func mouseExited(with event: NSEvent) { hovered = false }
    override func viewDidHide() { super.viewDidHide(); hovered = false }

    override func draw(_ dirtyRect: NSRect) {
        if isEnabled, hovered || isHighlighted, let tint = contentTintColor {
            tint.withAlphaComponent(isHighlighted ? 0.34 : 0.18).setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7).fill()
        }
        super.draw(dirtyRect)
    }
}

final class AreaView: NSView {
    var began: (() -> Void)?
    var done: ((CGRect?) -> Void)?
    private var drag: AreaDrag?
    private let hint: String
    private let actions = NSView(frame: CGRect(x: 0, y: 0, width: 184, height: 38))
    private let sizeLabel = NSTextField(labelWithString: "")
    var selection: CGRect? {
        didSet {
            needsDisplay = true
            actions.isHidden = selection == nil || drag != nil
            guard let rect = selection, drag == nil else { return }
            sizeLabel.stringValue = "\(Int(rect.width)) × \(Int(rect.height))"
            let x = min(bounds.width - 192, max(8, rect.maxX - 184))
            let y = rect.minY >= 56 ? rect.minY - 48 :
                rect.maxY + 56 <= bounds.height ? rect.maxY + 10 : max(8, rect.minY + 12)
            actions.setFrameOrigin(CGPoint(x: x, y: y))
        }
    }

    init(size: CGSize, engine: ClickEngine) {
        hint = engine.t("拖动框选点击范围 · Esc 取消", "Drag to select a click area · Esc to cancel")
        super.init(frame: CGRect(origin: .zero, size: size))
        actions.wantsLayer = true
        actions.layer?.cornerRadius = 10
        actions.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.94).cgColor
        actions.isHidden = true
        addSubview(actions)
        sizeLabel.frame = CGRect(x: 6, y: 10, width: 100, height: 18)
        sizeLabel.alignment = .center
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        sizeLabel.textColor = .white
        actions.addSubview(sizeLabel)
        func button(_ symbol: String, _ title: String, _ x: CGFloat, _ action: Selector, _ color: NSColor) {
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)!
            let button = AreaActionButton(image: image, target: self, action: action)
            button.isBordered = false
            button.symbolConfiguration = .init(pointSize: 15, weight: .semibold)
            button.contentTintColor = color
            button.frame = CGRect(x: x, y: 2, width: 34, height: 34)
            button.toolTip = title
            button.setAccessibilityLabel(title)
            actions.addSubview(button)
        }
        button("xmark", engine.t("取消框选", "Cancel selection"), 108, #selector(cancel), .systemRed)
        button("checkmark", engine.t("保存范围", "Save area"), 145, #selector(confirm), ClickerTheme.nsGreen)
    }

    required init?(coder: NSCoder) { fatalError() }
    @objc func cancel() { done?(nil) }
    @objc func confirm() {
        if let selection, drag == nil { done?(selection) }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
        guard let rect = selection, drag == nil else { return }
        addCursorRect(rect, cursor: .openHand)
        for x in [rect.minX, rect.maxX] {
            addCursorRect(CGRect(x: x - 7, y: rect.minY, width: 14, height: rect.height), cursor: .resizeLeftRight)
        }
        for y in [rect.minY, rect.maxY] {
            addCursorRect(CGRect(x: rect.minX, y: y - 7, width: rect.width, height: 14), cursor: .resizeUpDown)
        }
        addCursorRect(actions.frame, cursor: .arrow)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        began?()
        drag = AreaDrag(at: event.locationInWindow, selection: selection)
        actions.isHidden = true
    }
    override func mouseDragged(with event: NSEvent) {
        selection = drag?.rect(to: event.locationInWindow, in: bounds)
    }
    override func mouseUp(with event: NSEvent) {
        guard let drag else { return }
        let rect = drag.rect(to: event.locationInWindow, in: bounds)
        self.drag = nil
        if rect.width >= 4 && rect.height >= 4 { selection = rect }
        else { selection = nil }
        window?.invalidateCursorRects(for: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        let mask = NSBezierPath(rect: bounds)
        mask.windingRule = .evenOdd
        if let selection { mask.appendRect(selection) }
        NSColor.black.withAlphaComponent(0.32).setFill()
        mask.fill()
        guard let rect = selection else {
            let text = NSAttributedString(string: hint, attributes: [.font: NSFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: NSColor.white])
            let box = CGRect(x: bounds.midX - text.size().width / 2, y: bounds.maxY - 76, width: text.size().width, height: text.size().height)
            NSColor.black.withAlphaComponent(0.7).setFill()
            NSBezierPath(roundedRect: box.insetBy(dx: -14, dy: -8), xRadius: 10, yRadius: 10).fill()
            text.draw(in: box)
            return
        }
        // Keep the transparent interior hit-testable for dragging.
        NSColor.black.withAlphaComponent(0.01).setFill()
        NSBezierPath(rect: rect).fill()
        let border = NSBezierPath(rect: rect)
        border.lineWidth = 2
        ClickerTheme.nsGreen.setStroke()
        border.stroke()
        guard drag == nil else { return }
        for x in [rect.minX, rect.midX, rect.maxX] {
            for y in [rect.minY, rect.midY, rect.maxY] where x != rect.midX || y != rect.midY {
                let dot = NSBezierPath(ovalIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8))
                NSColor.white.setFill()
                dot.fill()
                dot.lineWidth = 1.5
                dot.stroke()
            }
        }
    }
}
