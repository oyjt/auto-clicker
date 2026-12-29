import AppKit
import SwiftUI

// WeChat green for surfaces, a deeper adaptive shade for readable glyphs.
enum ClickerTheme {
    static let nsGreen = NSColor(srgbRed: 7 / 255, green: 193 / 255, blue: 96 / 255, alpha: 1)
    static let nsAccent = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? nsGreen : NSColor(srgbRed: 3 / 255, green: 125 / 255, blue: 62 / 255, alpha: 1)
    }
    static let green = Color(nsColor: nsGreen)
    static let accent = Color(nsColor: nsAccent)
    private static func neutral(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let neutralHoverOpacity = 0.06
    static let canvas = neutral(0xFFFFFF, 0x1C1C1E)
    static let surface = neutral(0xFFFFFF, 0x29292D)
    static let subtle = neutral(0xF3F3F5, 0x353539)
    static let border = neutral(0xE2E2E7, 0x444449)
    static let strongBorder = neutral(0xCFCFD6, 0x606066)
    static let muted = neutral(0x606069, 0xB7B7C0)
    static let warning = neutral(0x975500, 0xFFC272)
    static let warningSurface = neutral(0xFFF6E6, 0x392E22)
    static let action = neutral(0x008548, 0x008548)
    static let hover = neutral(0x007A42, 0x007A42)
    static let pressed = neutral(0x006B39, 0x006B39)
    static let shortcut = neutral(0x737373, 0xAFB5BE)
    static let panel = RoundedRectangle(cornerRadius: 12, style: .continuous)
    static let control = RoundedRectangle(cornerRadius: 8, style: .continuous)
}

extension View {
    func clickPanel(selected: Bool = false, highlighted: Bool = false, warning: Bool = false) -> some View {
        background(warning ? ClickerTheme.warningSurface : ClickerTheme.surface, in: ClickerTheme.panel)
            .overlay {
                ClickerTheme.panel.strokeBorder(warning ? Color.orange : selected ? ClickerTheme.green :
                    highlighted ? ClickerTheme.strongBorder : ClickerTheme.border)
                    .allowsHitTesting(false)
            }
    }
}

struct ClickButtonStyle: ButtonStyle {
    enum Variant { case primary, outline, ghost, segment, link }
    let variant: Variant
    let height: CGFloat
    let horizontalInset: CGFloat
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    init(_ variant: Variant, height: CGFloat = 32, inset: CGFloat? = nil) {
        self.variant = variant
        self.height = height
        self.horizontalInset = inset ?? (variant == .outline ? 12 : variant == .primary ? 16 : 8)
    }

    func makeBody(configuration: Configuration) -> some View {
        let primary = variant == .primary
        let ghost = variant == .ghost || variant == .link
        let shape = RoundedRectangle(cornerRadius: height == 28 ? 6 : 8, style: .continuous)
        return configuration.label
            .font(.system(size: 13, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Color.white : variant == .segment || variant == .link ? ClickerTheme.accent : Color.primary)
            .padding(.horizontal, horizontalInset)
            .frame(minWidth: primary ? 76 : 32, minHeight: height)
            .background(primary ? (configuration.isPressed ? ClickerTheme.pressed : hovered && enabled ? ClickerTheme.hover : ClickerTheme.action) : ghost ? Color.clear : ClickerTheme.surface, in: shape)
            .overlay(shape.strokeBorder(variant == .outline ? ClickerTheme.strongBorder :
                                        variant == .segment ? ClickerTheme.border : .clear))
            .overlay(shape.fill(Color.primary.opacity(primary ? 0 : configuration.isPressed ? 0.12 : hovered && enabled ? ClickerTheme.neutralHoverOpacity : 0)))
            .contentShape(shape)
            .actionCursor()
            .opacity(enabled ? 1 : 0.45)
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovered)
    }
}

extension View {
    func numberField(invalid: Bool = false, focused: Bool = false) -> some View {
        modifier(NumberFieldStyle(invalid: invalid, focused: focused))
    }
}

private struct NumberFieldStyle: ViewModifier {
    let invalid: Bool
    let focused: Bool
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).multilineTextAlignment(.trailing).monospacedDigit()
            .padding(.horizontal, 12).frame(width: 100, height: 32)
            .background(ClickerTheme.canvas, in: ClickerTheme.control)
            .overlay {
                if focused {
                    ClickerTheme.control.stroke(invalid ? Color.red.opacity(0.14) : ClickerTheme.green.opacity(0.16), lineWidth: 4)
                        .allowsHitTesting(false)
                }
            }
            .overlay(ClickerTheme.control.strokeBorder(invalid ? Color.red : focused ? ClickerTheme.green : hovered && enabled ? Color.secondary : ClickerTheme.strongBorder)
                .allowsHitTesting(false))
            .onHover { hovered = $0 }
    }
}

extension View {
    func formCard() -> some View {
        padding(.horizontal, 16).padding(.vertical, 8).clickPanel()
    }
}

struct MenuFeedback: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .overlay(ClickerTheme.control.fill(Color.primary.opacity(enabled && hovered ? ClickerTheme.neutralHoverOpacity : 0))
                .allowsHitTesting(false))
            .actionCursor()
            .onHover { hovered = $0 }
    }
}

struct ChoiceMenu<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let choices: [(Value, String)]

    var body: some View {
        let current = choices.first { $0.0 == selection }?.1 ?? ""
        HStack {
            Text(title)
            Spacer()
            Text(current).lineLimit(1).fixedSize().padding(.leading, 12).padding(.trailing, 36)
                .frame(minWidth: 120, minHeight: 32, alignment: .leading)
                .overlay(alignment: .trailing) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ClickerTheme.muted).frame(width: 14).padding(.trailing, 12)
                }
                .background(ClickerTheme.canvas, in: ClickerTheme.control)
                .overlay(ClickerTheme.control.strokeBorder(ClickerTheme.strongBorder))
                .accessibilityHidden(true)
                .overlay {
                    ChoicePopup(title: title, selection: $selection, choices: choices)
                }
                .modifier(MenuFeedback())
        }
    }
}

// AppKit handles keyboard navigation and menu placement. SwiftUI draws the closed field.
private struct ChoicePopup<Value: Hashable>: NSViewRepresentable {
    let title: String
    @Binding var selection: Value
    let choices: [(Value, String)]

    final class Coordinator: NSObject {
        var parent: ChoicePopup
        init(_ parent: ChoicePopup) { self.parent = parent }

        @objc func choose(_ sender: NSPopUpButton) {
            let index = sender.indexOfSelectedItem
            if parent.choices.indices.contains(index) { parent.selection = parent.choices[index].0 }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.isTransparent = true
        button.target = context.coordinator
        button.action = #selector(Coordinator.choose(_:))
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.parent = self
        let labels = choices.map { $0.1 }
        if button.itemTitles != labels {
            button.removeAllItems()
            button.addItems(withTitles: labels)
        }
        button.selectItem(at: choices.firstIndex { $0.0 == selection } ?? -1)
        button.isEnabled = context.environment.isEnabled
        button.setAccessibilityLabel(title)
    }
}

private struct SelectedSegment: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

private struct SegmentIndicator: View, Animatable {
    var rect: CGRect

    var animatableData: CGRect.AnimatableData {
        get { rect.animatableData }
        set { rect.animatableData = newValue }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: rect.height == 28 ? 6 : 8, style: .continuous)
        shape.fill(ClickerTheme.surface)
            .overlay(shape.strokeBorder(ClickerTheme.border))
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
    }
}

struct SlidingSegments<Value: Hashable, Content: View>: View {
    let options: [Value]
    let selection: Value
    let height: CGFloat
    var enabled: (Value) -> Bool = { _ in true }
    let select: (Value) -> Void
    @ViewBuilder let label: (Value) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button { select(option) } label: {
                    label(option)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(selected ? ClickerTheme.accent : Color.primary)
                        .padding(.horizontal, 8)
                        .frame(minHeight: height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .actionCursor()
                .anchorPreference(key: SelectedSegment.self, value: .bounds) { selected ? $0 : nil }
                .accessibilityAddTraits(selected ? .isSelected : [])
                .disabled(!enabled(option))
            }
        }
        .backgroundPreferenceValue(SelectedSegment.self) { anchor in
            if let anchor {
                GeometryReader { track in
                    SegmentIndicator(rect: track[anchor])
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selection)
                }
            }
        }
        .padding(height == 28 ? 2 : 3)
        .background(ClickerTheme.subtle, in: height == 28 ? ClickerTheme.control : ClickerTheme.panel)
        .accessibilityElement(children: .contain)
    }
}

struct ClickCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 5) {
                let box = RoundedRectangle(cornerRadius: 3)
                box.fill(configuration.isOn ? ClickerTheme.action : ClickerTheme.surface)
                    .overlay {
                        if configuration.isOn {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                        } else {
                            box.strokeBorder(ClickerTheme.muted)
                        }
                    }
                    .frame(width: 14, height: 14)
                configuration.label
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.checkbox)
        }
    }
}

struct SwitchRow: View {
    let title: String
    @Binding var value: Bool

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: $value).labelsHidden().toggleStyle(.switch).actionCursor()
        }
    }
}

struct DragGrip: View {
    var body: some View {
        VStack(spacing: 3) {
            ForEach(0..<3) { _ in
                HStack(spacing: 3) {
                    Circle().frame(width: 2.5, height: 2.5)
                    Circle().frame(width: 2.5, height: 2.5)
                }
            }
        }
    }
}

// SwiftUI may expose a visibleRect larger than this overlay. Track only the control.
struct CursorRegion: NSViewRepresentable {
    let cursor: NSCursor
    final class Region: NSView {
        private var tracking: NSTrackingArea?
        private static weak var current: Region?
        var cursor: NSCursor? {
            didSet {
                if Self.current === self {
                    if NSCursor.current === oldValue, let cursor { cursor.set() }
                    else { restoreCursor(oldValue) }
                }
                window?.invalidateCursorRects(for: self)
                updateTrackingAreas()
            }
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private var cursorRect: NSRect { bounds.intersection(visibleRect) }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let tracking { removeTrackingArea(tracking) }
            tracking = nil
            let rect = cursorRect
            guard cursor != nil, !rect.isEmpty else {
                restoreCursor(cursor)
                return
            }
            let area = NSTrackingArea(rect: rect, options: [.activeAlways, .cursorUpdate, .mouseEnteredAndExited, .mouseMoved], owner: self)
            addTrackingArea(area)
            tracking = area
        }

        override func resetCursorRects() {
            let rect = cursorRect
            if let cursor, !rect.isEmpty { addCursorRect(rect, cursor: cursor) }
        }

        override func cursorUpdate(with event: NSEvent) {
            guard let cursor else { return }
            Self.current = self
            cursor.set()
        }
        override func mouseEntered(with event: NSEvent) { cursorUpdate(with: event) }
        override func mouseMoved(with event: NSEvent) { cursorUpdate(with: event) }
        override func mouseExited(with event: NSEvent) { restoreCursor(cursor) }
        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { restoreCursor(cursor) }
            super.viewWillMove(toWindow: newWindow)
        }

        private func restoreCursor(_ previous: NSCursor?) {
            guard Self.current === self else { return }
            Self.current = nil
            if NSCursor.current === previous { NSCursor.arrow.set() }
        }
    }
    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) {
        let next = context.environment.isEnabled ? cursor : nil
        guard view.cursor !== next else { return }
        view.cursor = next
    }
}

extension View {
    @ViewBuilder func actionCursor(_ cursor: NSCursor? = .pointingHand) -> some View {
        if let cursor {
            overlay { CursorRegion(cursor: cursor).allowsHitTesting(false).accessibilityHidden(true) }
        } else {
            self
        }
    }
}

struct HoverButtonStyle: ButtonStyle {
    var iconColor: Color = .primary
    var close = false
    var radius: CGFloat = 7
    var horizontalInset: CGFloat = 0
    static var disclosure: Self { Self(radius: 8, horizontalInset: 10) }
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let active = enabled && (hovered || configuration.isPressed)
        let tint = close ? Color.red : Color.primary
        let opacity = close ? 0.15 : ClickerTheme.neutralHoverOpacity
        return configuration.label
            .padding(.horizontal, horizontalInset)
            .contentShape(Rectangle())
            .foregroundStyle(close && active ? Color.red : iconColor)
            .background(tint.opacity(active ? (configuration.isPressed ? opacity * 2 : opacity) : 0),
                        in: RoundedRectangle(cornerRadius: radius))
            .opacity(enabled ? 1 : 0.45)
            .actionCursor()
            .onHover { hovered = $0 }
            .padding(.horizontal, -horizontalInset)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
    }
}
