import AppKit
import SwiftUI
import ClickerCore

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    init(size: CGSize) {
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
    }
}

enum ToolbarLayout {
    // Saved origins predate content sizing and refer to a 312 pt panel.
    static let legacyHalfWidth: CGFloat = 156
    static let height: CGFloat = 52
    static let cornerRadius: CGFloat = 10

    static func origin(saved: [Double]?, screens: [CGRect], preferred: CGRect, size: CGSize) -> CGPoint {
        if let saved, saved.count == 2, saved.allSatisfy(\.isFinite) {
            let point = CGPoint(x: saved[0], y: saved[1])
            let frame = CGRect(origin: point, size: size)
            if let screen = screens.first(where: {
                $0.contains(CGPoint(x: frame.midX, y: frame.midY)) &&
                frame.minY >= $0.minY && frame.maxY <= $0.maxY && size.width <= $0.width
            }) {
                return CGPoint(x: max(screen.minX, min(point.x, screen.maxX - size.width)), y: point.y)
            }
        }
        return CGPoint(x: max(preferred.minX, preferred.midX - size.width / 2),
                       y: max(preferred.minY, preferred.maxY - size.height - 16))
    }
}

@MainActor
final class OverlayController: NSObject, NSWindowDelegate {
    unowned let engine: ClickEngine
    private var control: FloatingPanel?
    private var targets: [UUID: FloatingPanel] = [:]
    private var editor: NSWindow?
    private var draft: PointDraft?

    func windowShouldClose(_ sender: NSWindow) -> Bool { confirmChanges() }

    func finishEditing() -> Bool {
        guard isEditingPoint else { return true }
        guard confirmChanges() else { return false }
        editor?.close()
        return true
    }

    var hasPendingChanges: Bool { isEditingPoint && draft?.hasChanges == true }

    func closeEditorIfDeleting(_ id: UUID) {
        if draft?.point.id == id { editor?.close() }
    }

    private var confirming = false
    private func confirmChanges() -> Bool {
        guard !confirming else { return false }
        guard let draft, draft.hasChanges else { return true }
        NSApp.activate(ignoringOtherApps: true)
        editor?.makeKeyAndOrderFront(nil)
        confirming = true
        defer { confirming = false }
        let alert = NSAlert()
        alert.messageText = engine.t("保存此位置的修改？", "Save changes to this target?")
        if engine.paused {
            alert.informativeText = engine.t("保存修改将重置暂停进度。", "Saving changes will reset paused progress.")
        }
        alert.addButton(withTitle: engine.t("保存", "Save")).isEnabled = draft.canSave
        alert.addButton(withTitle: engine.t("取消", "Cancel")).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: engine.t("放弃修改", "Discard Changes"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: engine.updatePoint(draft.point); return true
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }
    var isEditingPoint: Bool { editor?.isVisible == true || editor?.isMiniaturized == true }
    private var feedback: FloatingPanel?
    private var dismissal: Task<Void, Never>?

    func presentFeedback(_ text: String, requiresPermission: Bool) -> Bool {
        dismissFeedback()
        if requiresPermission || control?.isVisible != true {
            showMain()
            return false
        }
        guard let control, let screen = control.screen else { showMain(); return false }
        if mainWindow?.isKeyWindow == true { return false }
        let view = NSHostingView(rootView: Text(verbatim: text)
            .fixedSize(horizontal: false, vertical: true).padding(12).frame(width: control.frame.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10)))
        let panel = FloatingPanel(size: view.fittingSize)
        panel.ignoresMouseEvents = true
        panel.contentView = view
        let below = control.frame.minY - panel.frame.height - 4
        panel.setFrameOrigin(CGPoint(x: control.frame.minX, y: below >= screen.visibleFrame.minY ? below : control.frame.maxY + 4))
        panel.orderFrontRegardless()
        feedback = panel
        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            self?.dismissFeedback()
        }
        return true
    }

    private func dismissFeedback() {
        dismissal?.cancel()
        feedback?.orderOut(nil)
        feedback = nil
    }

    private let defaults: UserDefaults
    private let positionKey = "clicker.toolbar.origin.v1"

    init(engine: ClickEngine, defaults: UserDefaults = .standard) {
        self.engine = engine
        self.defaults = defaults
    }

    private func availableOrigin(saved: [Double]?, size: CGSize) -> CGPoint {
        let screens = NSScreen.screens.map(\.visibleFrame)
        let preferred = NSScreen.main?.visibleFrame ?? screens.first ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        return ToolbarLayout.origin(saved: saved, screens: screens, preferred: preferred, size: size)
    }

    func rememberPosition() {
        guard let control else { return }
        let point = availableOrigin(saved: [control.frame.minX, control.frame.minY], size: control.frame.size)
        control.setFrameOrigin(point)
        // Keep the existing preference in fixed-mode coordinates so either mode restores the same center.
        let savedX = control.frame.midX - ToolbarLayout.legacyHalfWidth
        defaults.set([Double(savedX), Double(point.y)], forKey: positionKey)
    }

    func resetPosition() {
        defaults.removeObject(forKey: positionKey)
        if let control { control.setFrameOrigin(availableOrigin(saved: nil, size: control.frame.size)) }
    }

    func toolbarPanel() -> FloatingPanel {
        if let control { return control }
        let host = NSHostingView(rootView: FloatingControls(engine: engine, controller: self))
        let size = CGSize(width: ceil(host.fittingSize.width), height: ToolbarLayout.height)
        let panel = FloatingPanel(size: size)
        host.sizingOptions = []
        panel.contentView = host
        var saved = defaults.array(forKey: positionKey) as? [Double]
        if saved?.count == 2 { saved?[0] += ToolbarLayout.legacyHalfWidth - size.width / 2 }
        panel.setFrameOrigin(availableOrigin(saved: saved, size: size))
        control = panel
        return panel
    }

    func show() {
        let control = toolbarPanel()
        control.alphaValue = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0
        control.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
            control.animator().alphaValue = 1
        }
        refresh()
    }

    func redrawHighlights(_ previous: UUID?, _ current: UUID?) {
        if let previous { targets[previous]?.contentView?.needsDisplay = true }
        if let current { targets[current]?.contentView?.needsDisplay = true }
    }

    func hide() {
        dismissFeedback()
        control?.orderOut(nil)
        targets.values.forEach { $0.orderOut(nil) }
    }

    // An attached hosting view may still report the old window width during a mode change.
    // Use the unconstrained SwiftUI row measurement and keep the vertical bounds constant.
    func fitToolbar(width: CGFloat) {
        guard let control, width.isFinite, width > 0 else { return }
        let size = CGSize(width: ceil(width), height: ToolbarLayout.height)
        let x = control.frame.midX - size.width / 2
        let origin = availableOrigin(saved: [x, control.frame.minY], size: size)
        let frame = CGRect(origin: origin, size: size)
        if frame != control.frame { control.setFrame(frame, display: true) }
    }

    func refresh() {
        if engine.running { dismissFeedback() }
        if let control { fitToolbar(width: control.frame.width) }

        if isEditingPoint, let index = engine.plan.points.firstIndex(where: { $0.id == draft?.point.id }) {
            editor?.title = engine.t("点击位置", "Click target") + " \(index + 1) · " + engine.kindName(engine.plan.points[index].kind)
        }
        let ids = Set(engine.plan.points.map(\.id))
        for id in Array(targets.keys) where !ids.contains(id) {
            targets.removeValue(forKey: id)?.close()
        }
        for (index, point) in engine.plan.points.enumerated() {
            let panel = targets[point.id] ?? FloatingPanel(size: CGSize(width: 64, height: 64))
            if targets[point.id] == nil {
                panel.contentView = TargetView(engine: engine, controller: self, id: point.id, number: index + 1)
                targets[point.id] = panel
            }
            if let view = panel.contentView as? TargetView {
                view.number = index + 1
                view.needsDisplay = true
                view.setAccessibilityLabel(engine.t("点击位置 \(index + 1)，拖动移动，长按编辑", "Target \(index + 1). Drag to move, hold to edit."))
            }
            panel.setFrameOrigin(CGPoint(x: point.x - 32, y: point.y - 32))
            panel.ignoresMouseEvents = engine.running
            if !point.disabled && !engine.unavailable(point) && !engine.followsPointer && engine.enabled && engine.targetsVisible { panel.orderFrontRegardless() }
            else { panel.orderOut(nil) }
        }
        control?.appearance = NSApp.appearance
        targets.values.forEach { $0.appearance = NSApp.appearance }
        editor?.appearance = NSApp.appearance
        control?.contentView?.needsDisplay = true
    }

    func toggleVisibility() {
        engine.targetsVisible.toggle()
        refresh()
    }

    func coversControl(_ point: CGPoint) -> Bool {
        control.map { $0.isVisible && $0.frame.insetBy(dx: -5, dy: -5).contains(point) } ?? false
    }

    func edit(_ id: UUID) {
        guard !engine.running, let point = engine.plan.points.first(where: { $0.id == id }) else { return }
        if isEditingPoint && draft?.point.id == id {
            editor?.makeKeyAndOrderFront(nil)
            return
        }
        guard finishEditing() else { return }
        engine.selection = id
        let draft = PointDraft(point)
        self.draft = draft
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: PointEditor.contentSize), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = engine.t("点击位置", "Click target") + " \((engine.plan.points.firstIndex(where: { $0.id == id }) ?? 0) + 1) · " + engine.kindName(point.kind)
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.delegate = self
        window.contentView = NSHostingView(rootView: PointEditor(engine: engine, draft: draft, close: { [weak window] in window?.close() }))
        window.center()
        editor = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func showSettings() {
        if engine.running { engine.pause() }
        NSApp.activate(ignoringOtherApps: true)
        engine.openSettings?()
    }

    private var mainWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "main" || $0.title == "自动点击器" || $0.title == "Auto Clicker" }
    }

    func showMain() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = mainWindow {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else { engine.openMain?() }
    }
}

struct FloatingControls: View {
    @ObservedObject var engine: ClickEngine
    let controller: OverlayController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: String?

    var body: some View {
        HStack(spacing: 2) {
            WindowDragHandle(label: engine.t("拖动操作栏", "Drag toolbar"), onDragBegan: { engine.pause() }, onDragEnded: { controller.rememberPosition() })
                .overlay {
                    DragGrip()
                    .foregroundStyle(Color.secondary)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .frame(width: 24, height: 32).help(engine.t("拖动操作栏，将中断运行", "Drag toolbar; interrupts clicking"))
            control(engine.runSymbol, engine.runActionTitle, primary: true) { engine.toggleRunning(fromButton: true) }.disabled(!engine.canToggleRun)
            separator
            HStack(spacing: 2) {
                if engine.running || engine.paused {
                    ZStack {
                        Text("00:00:00").font(.caption2).monospacedDigit().hidden()
                        VStack(spacing: 0) {
                            HStack(spacing: 2) {
                                if engine.running && !engine.globalEscapeAvailable {
                                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                        .accessibilityLabel(engine.t("Esc 不可用", "Esc unavailable"))
                                }
                                Text(engine.countdown > 0 ? "\(engine.countdown)…" : engine.statusTitle)
                                    .foregroundStyle(engine.running ? ClickerTheme.accent : .orange)
                            }.font(.caption2)
                            if engine.plan.duration != nil {
                                TimelineView(.periodic(from: .now, by: 1)) { _ in
                                    Text(engine.clockText).monospacedDigit().font(.caption2)
                                }
                            } else {
                                Text(engine.completedClicks.formatted(.number.notation(.compactName)))
                                    .monospacedDigit().font(.caption)
                            }
                        }
                    }.lineLimit(1)
                        .help(engine.running && !engine.globalEscapeAvailable
                              ? engine.t("Esc 不可用，按 \(engine.runKey.value) 中断", "Esc unavailable. Interrupt with \(engine.runKey.value)")
                              : engine.pauseHint ?? engine.completedClicks.formatted())
                    if !engine.followsPointer { control("stop.fill", engine.stopHelp) { engine.stop() } }
                } else if engine.followsPointer {
                    Text(engine.t("跟随鼠标", "Follow pointer")).font(.caption)
                } else {
                    control("plus", engine.t("新增点击位置", "Add target")) { engine.addPoint() }.disabled(!engine.canAddPoint)
                    control("minus", engine.t("删除选中位置", "Remove selected target")) { engine.deletePoint() }.disabled(engine.plan.points.count <= 1)
                }
            }.padding(.horizontal, 4)
            if !engine.followsPointer {
                control(engine.visibilitySymbol, engine.targetsVisible ? engine.t("隐藏点击位置", "Hide targets") : engine.t("显示点击位置", "Show targets")) { controller.toggleVisibility() }
            }
            control("gearshape", engine.t("打开设置", "Open settings")) { controller.showSettings() }
            separator
            control("xmark", engine.controlsHelp) { engine.setEnabled(false) }
        }
        .padding(.horizontal, 8)
        .frame(height: ToolbarLayout.height - 8)
        .background {
            RoundedRectangle(cornerRadius: ToolbarLayout.cornerRadius)
                .fill(ClickerTheme.green.opacity(engine.running ? 0.08 : 0))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: engine.running)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: ToolbarLayout.cornerRadius, style: .continuous))
        .contextMenu {
            Button(engine.followsPointer ? engine.t("取消", "Cancel") : engine.stopTitle) { engine.stop() }
                .disabled(!engine.running && !engine.paused)
            Divider()
            Button(engine.t("回到顶部居中", "Move to top center")) { controller.resetPosition() }
        }
        .padding(4)
        .fixedSize(horizontal: true, vertical: false)
        .background {
            GeometryReader { geometry in
                Color.clear.onChange(of: geometry.size.width) { width in
                    DispatchQueue.main.async { controller.fitToolbar(width: width) }
                }
            }
        }
        .tint(ClickerTheme.accent)
    }

    private var separator: some View {
        Rectangle().fill(.primary.opacity(0.09)).frame(width: 1, height: 18).padding(.horizontal, 6)
    }

    private func control(_ symbol: String, _ title: String, primary: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: primary ? 19 : 14, weight: .medium))
                .frame(width: primary ? 36 : 32, height: 32)
                .foregroundStyle(primary ? ClickerTheme.accent : (symbol == "xmark" && hovered == symbol ? Color.red : Color.primary.opacity(0.8)))
                .background(hovered == symbol ? (symbol == "xmark" ? Color.red.opacity(0.15) : Color.primary.opacity(0.06)) : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title)
        .onHover { hovered = $0 ? symbol : nil }
    }
}

private struct WindowDragHandle: NSViewRepresentable {
    let label: String
    let onDragBegan: () -> Void
    let onDragEnded: () -> Void
    func makeNSView(context: Context) -> DragView {
        let view = DragView()
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.button)
        return view
    }
    func updateNSView(_ view: DragView, context: Context) {
        view.setAccessibilityLabel(label)
        view.onDragBegan = onDragBegan
        view.onDragEnded = onDragEnded
    }
    final class DragView: NSView {
        var onDragBegan: (() -> Void)?
        var onDragEnded: (() -> Void)?
        private var startMouse = CGPoint.zero
        private var startOrigin = CGPoint.zero
        private var tracking: NSTrackingArea?
        private var dragging = false

        override func updateTrackingAreas() {
            if let tracking { removeTrackingArea(tracking) }
            super.updateTrackingAreas()
            let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect], owner: self)
            addTrackingArea(area)
            tracking = area
        }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func cursorUpdate(with event: NSEvent) { (dragging ? NSCursor.closedHand : NSCursor.openHand).set() }
        override func mouseEntered(with event: NSEvent) { cursorUpdate(with: event) }
        override func mouseExited(with event: NSEvent) { if !dragging { NSCursor.arrow.set() } }
        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            onDragBegan?()
            startMouse = NSEvent.mouseLocation
            startOrigin = window.frame.origin
            dragging = true
            window.disableCursorRects()
            NSCursor.closedHand.push()
        }
        override func mouseDragged(with event: NSEvent) {
            guard dragging else { return }
            let mouse = NSEvent.mouseLocation
            window?.setFrameOrigin(CGPoint(x: startOrigin.x + mouse.x - startMouse.x,
                                           y: startOrigin.y + mouse.y - startMouse.y))
            NSCursor.closedHand.set()
        }
        override func mouseUp(with event: NSEvent) { finishDrag() }
        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { finishDrag() }
            super.viewWillMove(toWindow: newWindow)
        }
        private func finishDrag() {
            guard dragging else { return }
            dragging = false
            NSCursor.pop()
            if let window {
                window.enableCursorRects()
                window.invalidateCursorRects(for: self)
                let inside = bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
                (inside ? NSCursor.openHand : NSCursor.arrow).set()
            }
            onDragEnded?()
        }
    }
}

@MainActor
final class TargetView: NSView {
    unowned let engine: ClickEngine
    unowned let controller: OverlayController
    let id: UUID
    var number: Int
    private var origin = CGPoint.zero
    private var startMouse = CGPoint.zero
    private var timer: Timer?
    private var moved = false

    init(engine: ClickEngine, controller: OverlayController, id: UUID, number: Int) {
        self.engine = engine; self.controller = controller; self.id = id; self.number = number
        super.init(frame: CGRect(x: 0, y: 0, width: 64, height: 64))
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func mouseEntered(with event: NSEvent) { engine.highlight(id, active: true) }
    override func mouseExited(with event: NSEvent) { engine.highlight(id, active: false) }
    override func draw(_ dirtyRect: NSRect) {
        let highlighted = engine.highlightedPoint == id
        let selected = !engine.running && engine.selection == id
        let color = engine.running || highlighted || selected ? ClickerTheme.nsAccent : NSColor.labelColor
        if highlighted {
            color.withAlphaComponent(0.25).setStroke()
            let halo = NSBezierPath(ovalIn: bounds.insetBy(dx: 7, dy: 7))
            halo.lineWidth = 3
            halo.stroke()
        }
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 11, dy: 11))
        NSColor.windowBackgroundColor.withAlphaComponent(engine.running ? 0.86 : 0.94).setFill()
        circle.fill()
        if engine.running {
            ClickerTheme.nsAccent.withAlphaComponent(0.10).setFill()
            circle.fill()
        }
        color.setStroke(); circle.lineWidth = selected ? 3 : 1.7; circle.stroke()
        let lines = NSBezierPath()
        for (start, end) in [(CGPoint(x: 32, y: 3), CGPoint(x: 32, y: 16)), (CGPoint(x: 32, y: 48), CGPoint(x: 32, y: 61)), (CGPoint(x: 3, y: 32), CGPoint(x: 16, y: 32)), (CGPoint(x: 48, y: 32), CGPoint(x: 61, y: 32))] {
            lines.move(to: start); lines.line(to: end)
        }
        lines.lineWidth = 1.7; lines.stroke()
        let text = "\(number)" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 20, weight: .medium), .foregroundColor: color]
        let size = text.size(withAttributes: attributes)
        text.draw(at: CGPoint(x: (64 - size.width) / 2, y: (64 - size.height) / 2), withAttributes: attributes)
    }
    override func mouseDown(with event: NSEvent) {
        engine.selection = id
        startMouse = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        moved = false
        if event.clickCount == 2 { controller.edit(id); return }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.moved else { return }
                self.controller.edit(self.id)
            }
        }
    }
    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        if hypot(mouse.x - startMouse.x, mouse.y - startMouse.y) > 3 { moved = true; timer?.invalidate() }
        guard moved else { return }
        window?.setFrameOrigin(CGPoint(x: origin.x + mouse.x - startMouse.x, y: origin.y + mouse.y - startMouse.y))
    }
    override func mouseUp(with event: NSEvent) {
        timer?.invalidate()
        if moved, let frame = window?.frame { engine.movePoint(id, to: CGPoint(x: frame.midX, y: frame.midY)) }
    }
    override func rightMouseDown(with event: NSEvent) { controller.edit(id) }
    override func accessibilityPerformPress() -> Bool { controller.edit(id); return true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
}
