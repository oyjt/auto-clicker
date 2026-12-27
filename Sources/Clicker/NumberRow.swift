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
    @ObservedObject var engine: ClickEngine
    let field: ClickEngine.Input
    let title: String
    @Binding var value: Value
    let range: ClosedRange<Value>
    let format: Format
    @State private var draft: String?
    @FocusState private var focused: Bool

    private var limits: String {
        format.format(range.lowerBound) + "–" + format.format(range.upperBound)
            + (Value.self == Double.self ? engine.t("，最多两位小数", ", up to 2 decimals") : "")
    }

    @MainActor private func commit() {
        guard let draft else { return }
        engine.commitField = nil
        if let number = parseFieldNumber(draft, range: range), value != number { value = number }
        self.draft = nil
    }

    var body: some View {
        let invalid = engine.invalidInputs[field] != nil
        VStack(alignment: .trailing, spacing: 4) {
            TextField(title, text: Binding(get: {
                engine.invalidInputs[field] ?? draft ?? format.format(value)
            }, set: { text in
                let valid = parseFieldNumber(text, range: range) != nil
                draft = valid ? text : nil
                engine.invalidInputs[field] = valid ? nil : text
                engine.commitField = valid ? { commit() } : nil
            }))
            .labelsHidden().numberField(invalid: invalid, focused: focused)
            .focused($focused)
            .foregroundStyle(invalid ? Color.red : Color.primary)
            .help(limits)
            .onSubmit { commit() }
            .onChange(of: focused) { active in if !active { commit() } }
            .onDisappear { commit() }
            .onChange(of: value) { _ in
                if draft != nil { engine.commitField = nil; draft = nil }
            }
            if invalid {
                Text(limits).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                Button(engine.t("还原", "Restore")) { engine.invalidInputs[field] = nil }
                    .buttonStyle(.link).actionCursor().accessibilityLabel(engine.t("还原", "Restore ") + title)
            }
        }
    }
}

struct NumberRow: View {
    let field: ClickEngine.Input
    let title: String
    @Binding var value: Double
    let unit: String
    let range: ClosedRange<Double>
    let workspace: ClickEngine

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            Spacer()
            ValidatedNumber(engine: workspace, field: field, title: title, value: $value, range: range,
                            format: FloatingPointFormatStyle<Double>.number.grouping(.never).precision(.fractionLength(0...2)))
            Text(unit).font(.system(size: 12)).foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
        }
    }
}
