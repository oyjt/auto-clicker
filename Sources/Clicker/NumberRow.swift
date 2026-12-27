import AppKit
import SwiftUI
import ClickerCore

func parseFieldNumber<Value: Comparable & LosslessStringConvertible>(
    _ text: String, range: ClosedRange<Value>
) -> Value? {
    let parts = text.components(separatedBy: Locale.current.decimalSeparator ?? ".")
    guard parts.count == 1 || (Value.self == Double.self && parts.count == 2 && parts[1].count <= 2)
    else { return nil }

    // Normalize localized digits before using Swift's overflow-safe numeric initializers.
    var normalized = ""
    for part in parts {
        guard !part.isEmpty else { return nil }
        if !normalized.isEmpty { normalized.append(".") }
        for scalar in part.unicodeScalars {
            guard scalar.properties.numericType == .decimal,
                  let digit = scalar.properties.numericValue else { return nil }
            normalized.append(String(Int(digit)))
        }
    }
    guard let number = Value(normalized), range.contains(number) else { return nil }
    return number
}

struct ValidatedNumber<Value: Comparable & LosslessStringConvertible, Format: FormatStyle>: View where Format.FormatInput == Value, Format.FormatOutput == String {
    let engine: ClickEngine
    let title: String
    @Binding var value: Value
    let range: ClosedRange<Value>
    let format: Format
    @State private var draft: String?
    @FocusState private var focused: Bool

    private var parsed: Value? {
        guard let draft else { return value }
        return parseFieldNumber(draft, range: range)
    }

    @MainActor private func commit() {
        guard draft != nil else { return }
        engine.commitField = nil
        if let number = parsed, value != number { value = number }
        draft = nil
    }

    var body: some View {
        TextField(title, text: Binding(get: { draft ?? format.format(value) }, set: { text in
            draft = text
            engine.commitField = { commit() }
        }))
            .labelsHidden().numberField(invalid: parsed == nil, focused: focused)
            .focused($focused)
            .foregroundStyle(parsed == nil ? Color.red : Color.primary)
            .help(format.format(range.lowerBound) + " – " + format.format(range.upperBound))
            .onSubmit { commit() }
            .onChange(of: focused) { active in
                if !active { commit() }
            }
            .onDisappear { if draft != nil { engine.commitField = nil } }
            .onChange(of: value) { _ in
                if draft != nil { engine.commitField = nil; draft = nil }
            }
    }
}

struct NumberRow: View {
    let title: String
    @Binding var value: Double
    let unit: String
    let range: ClosedRange<Double>
    let workspace: ClickEngine

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            Spacer()
            ValidatedNumber(engine: workspace, title: title, value: $value, range: range,
                            format: FloatingPointFormatStyle<Double>.number.grouping(.never).precision(.fractionLength(0...2)))
            Text(unit).font(.system(size: 12)).foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
        }
    }
}
