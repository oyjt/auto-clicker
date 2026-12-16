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
    static let action = Color(.sRGB, red: 0, green: 131 / 255, blue: 67 / 255)
}

struct RunButtonStyle: ButtonStyle {
    let primary: Bool
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(primary ? Color.white : Color.primary)
            .padding(.horizontal, 16)
            .frame(minWidth: 92, minHeight: 32)
            .background(primary ? ClickerTheme.action : Color.primary.opacity(0.10), in: shape)
            .overlay(shape.fill(Color.black.opacity(configuration.isPressed ? 0.16 : hovered ? 0.07 : 0)))
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
