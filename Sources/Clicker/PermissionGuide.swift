import AppKit
import SwiftUI

@MainActor
func permissionPanel(engine: ClickEngine, app: URL, dismiss: @escaping () -> Void) -> FloatingPanel {
    let view = NSHostingView(rootView: PermissionGuide(engine: engine, app: app, dismiss: dismiss))
    let panel = FloatingPanel(size: view.fittingSize)
    panel.hasShadow = true
    panel.contentView = view
    panel.title = engine.t("辅助功能授权指引", "Accessibility setup")
    return panel
}

private struct PermissionGuide: View {
    @ObservedObject var engine: ClickEngine
    let app: URL
    let dismiss: () -> Void
    @State private var hovered = false
    @State private var dragging = false

    var body: some View {
        let name = engine.t("自动点击器", "Auto Clicker")
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.up").font(.system(size: 21, weight: .heavy)).foregroundStyle(ClickerTheme.accent)
                    .frame(width: 32)
                Text(engine.t("将“自动点击器”拖到上面的列表中以完成授权", "Drag Auto Clicker to the list above to allow access"))
                    .font(.system(size: 14, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }.buttonStyle(HoverButtonStyle(radius: 11)).accessibilityLabel(engine.t("关闭指引", "Close guide"))
            }
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 36, height: 36)
                Text(name).fontWeight(.medium)
                Spacer()
            }
            .padding(.horizontal, 6).padding(.vertical, 6)
            .opacity(dragging ? 0 : 1)
            .background(hovered && !dragging ? ClickerTheme.green.opacity(0.09) : ClickerTheme.subtle, in: ClickerTheme.control)
            .overlay(AppDragSource(app: app, dragging: $dragging))
            .onHover { hovered = $0 }
            .accessibilityElement(children: .combine)
            .help(app.path)
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 16)
        .frame(minWidth: 390, idealWidth: 484, maxWidth: .infinity)
        .background(ClickerTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(ClickerTheme.border))
    }
}

// Capture only the SwiftUI row behind the transparent drag source.
@MainActor
func permissionDragImage(for row: NSView) -> NSImage? {
    guard let host = row.window?.contentView, row.bounds.width > 0 else { return nil }
    let rect = row.convert(row.bounds, to: host)
    guard let rep = host.bitmapImageRepForCachingDisplay(in: rect) else { return nil }
    host.cacheDisplay(in: rect, to: rep)
    let image = NSImage(size: CGSize(width: row.bounds.width * 0.42, height: row.bounds.height * 0.42))
    image.addRepresentation(rep)
    return image
}

// Offer the running bundle as a Finder file URL. Never let a drop move the app.
private struct AppDragSource: NSViewRepresentable {
    let app: URL
    @Binding var dragging: Bool
    func makeNSView(context: Context) -> DragView { DragView(app: app, dragging: $dragging) }
    func updateNSView(_ view: DragView, context: Context) {}

    final class DragView: NSView, NSDraggingSource {
        let app: URL
        @Binding var dragging: Bool
        init(app: URL, dragging: Binding<Bool>) {
            _dragging = dragging
            self.app = app
            super.init(frame: .zero)
        }
        required init?(coder: NSCoder) { nil }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with event: NSEvent) {}
        override func mouseDragged(with event: NSEvent) {
            guard !dragging, let image = permissionDragImage(for: self) else { return }
            let item = NSDraggingItem(pasteboardWriter: app as NSURL)
            let point = convert(event.locationInWindow, from: nil)
            // Keep the grab point at the same relative position on the smaller row.
            let scale = image.size.width / bounds.width
            let origin = CGPoint(x: point.x * (1 - scale), y: point.y * (1 - scale))
            item.setDraggingFrame(CGRect(origin: origin, size: image.size), contents: image)
            dragging = true
            beginDraggingSession(with: [item], event: event, source: self)
        }
        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            dragging = false
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            .copy
        }
    }
}

// WindowServer bounds use a top-left origin on the primary display.
// Estimate the sidebar width without inspecting the Settings accessibility tree.
enum PermissionGuideLayout {
    static func frame(window: CGRect, primaryTop: CGFloat, screens: [CGRect], height: CGFloat) -> CGRect? {
        let bounds = CGRect(x: window.minX, y: primaryTop - window.maxY, width: window.width, height: window.height)
        let visible = screens.map { bounds.intersection($0) }
            .max { $0.width * $0.height < $1.width * $1.height }
        guard let visible, visible.width >= 406, visible.height >= height + 32 else { return nil }
        let width = min(520, max(390, visible.maxX - bounds.minX - 232), visible.width - 16)
        return CGRect(x: visible.maxX - width - 8, y: visible.minY + 16, width: width, height: height)
    }
}

@MainActor
final class PermissionGuideTracker {
    private let panel: FloatingPanel
    private var timer: Timer?
    private var deadline = Date().addingTimeInterval(10)

    init(panel: FloatingPanel) {
        self.panel = panel
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            Task { @MainActor in self.update() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        panel.orderOut(nil)
        panel.contentView = nil
    }

    private func update() {
        guard timer != nil else { return }
        guard let settings = NSWorkspace.shared.frontmostApplication,
              settings.bundleIdentifier == "com.apple.systempreferences",
              let primary = NSScreen.screens.first,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let window = windows.first(where: {
                  $0[kCGWindowOwnerPID as String] as? pid_t == settings.processIdentifier &&
                  $0[kCGWindowLayer as String] as? Int == 0
              }),
              let bounds = window[kCGWindowBounds as String] as? NSDictionary,
              let rect = CGRect(dictionaryRepresentation: bounds),
              let frame = PermissionGuideLayout.frame(window: rect, primaryTop: primary.frame.maxY,
                  screens: NSScreen.screens.map(\.visibleFrame), height: panel.frame.height) else {
            // A window can briefly disappear during a display or Space change.
            if panel.isVisible { panel.orderOut(nil) }
            if Date() > deadline { stop() }
            return
        }
        deadline = Date().addingTimeInterval(10)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}
