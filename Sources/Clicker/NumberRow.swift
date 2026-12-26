import AppKit
import SwiftUI
import ClickerCore

struct ValidatedNumber<Value: Comparable, Format: ParseableFormatStyle>: View where Format.FormatInput == Value, Format.FormatOutput == String {
    let engine: ClickEngine
    let title: String
    @Binding var value: Value
    let range: ClosedRange<Value>
    let format: Format
    @State private var draft: String?
    @FocusState private var focused: Bool

    private var parsed: Value? {
        guard let draft else { return value }
        let separator = Locale.current.decimalSeparator ?? "."
        let parts = draft.components(separatedBy: separator)
        guard parts.count == 1 || (Value.self == Double.self && parts.count == 2 && parts[1].count <= 2),
              parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }),
              let number = try? format.parseStrategy.parse(draft), range.contains(number) else { return nil }
        return number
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
            .labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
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
    var workspace: ClickEngine? = nil
    var body: some View {
        HStack {
            Text(title); Spacer()
            if let workspace {
                ValidatedNumber(engine: workspace, title: title, value: $value, range: range,
                                format: FloatingPointFormatStyle<Double>.number.grouping(.never).precision(.fractionLength(0...2)))
                    .frame(width: 95)
            } else {
                TextField("", value: $value, format: .number.grouping(.never).precision(.fractionLength(0...2)))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 95)
                    .foregroundStyle(value.isFinite && range.contains(value) ? Color.primary : Color.red)
                    .accessibilityLabel(title)
            }
            Text(unit).foregroundStyle(.secondary).frame(width: 24, alignment: .leading)
        }
    }
}
