import SwiftUI
import ClickerCore

final class PointDraft: ObservableObject {
    let original: ClickPoint
    @Published var point: ClickPoint
    @Published var repetitionText: String {
        didSet {
            if let count = parsedRepetitions { point.repetitions = count }
        }
    }

    private var parsedRepetitions: Int? {
        parseFieldNumber(repetitionText, range: ClickPoint.repetitionRange)
    }

    var invalidRepetitions: Bool { parsedRepetitions == nil }
    enum Field: CaseIterable {
        case delay, hold, radius, randomDelay

        var key: WritableKeyPath<ClickPoint, Double> {
            switch self {
            case .delay: return \.delay
            case .hold: return \.hold
            case .radius: return \.radius
            case .randomDelay: return \.randomDelay
            }
        }

        var range: ClosedRange<Double> {
            switch self {
            case .delay: return ClickPoint.delayRange
            case .hold: return ClickPoint.holdRange
            case .radius: return ClickPoint.radiusRange
            case .randomDelay: return ClickPoint.randomDelayRange
            }
        }

        @MainActor func label(_ engine: ClickEngine) -> String {
            switch self {
            case .delay: return engine.t("点击前延迟", "Delay before click")
            case .hold: return engine.t("按住时长", "Hold duration")
            case .radius: return engine.t("位置随机半径", "Position radius")
            case .randomDelay: return engine.t("随机延迟 ±", "Random delay ±")
            }
        }
    }

    @Published private(set) var inputs: [Field: String] = [:]
    @Published private(set) var invalid: Set<Field> = []

    func edit(_ field: Field, text: String) {
        inputs[field] = text
        guard let value = parseFieldNumber(text, range: field.range) else {
            invalid.insert(field)
            return
        }
        invalid.remove(field)
        point[keyPath: field.key] = value
    }

    var firstError: Field? {
        Field.allCases.first { invalid.contains($0) && (!point.inheritsDefaults || $0 == .randomDelay) }
    }

    var canSave: Bool { !invalidRepetitions && firstError == nil && point.isValid }
    var hasChanges: Bool { invalidRepetitions || firstError != nil || point != original }

    init(_ point: ClickPoint) {
        original = point
        self.point = point
        repetitionText = String(point.repetitions)
    }
}

struct PointEditor: View {
    static let contentSize = CGSize(width: 440, height: 410)

    @ObservedObject var engine: ClickEngine
    @ObservedObject var draft: PointDraft
    private var point: ClickPoint { draft.point }
    let close: () -> Void
    @FocusState private var focusedField: PointDraft.Field?

    private func field(_ field: PointDraft.Field) -> some View {
        let inherited = point.inheritsDefaults && field != .randomDelay
        let value = engine.plan.resolved(point)[keyPath: field.key]
        let formatted = value.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
        let title = field.label(engine)
        return HStack(spacing: 6) {
            Text(title)
            Spacer()
            TextField(title, text: Binding(get: { inherited ? formatted : draft.inputs[field] ?? formatted },
                                           set: { draft.edit(field, text: $0) }))
                .labelsHidden().focused($focusedField, equals: field)
                .numberField(invalid: !inherited && draft.invalid.contains(field), focused: focusedField == field)
                .disabled(inherited)
            Text(field == .radius ? "pt" : "ms").font(.system(size: 12))
                .foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
        }
    }

    @State var tab = 0
    @FocusState private var editingCount: Bool

    private var validationError: String? {
        if draft.invalidRepetitions {
            return engine.t("通用设置中的重复次数应为 1–100,000。", "General · Repetitions must be 1–100,000.")
        }
        if let field = draft.firstError {
            let limits = "\(Int(field.range.lowerBound))–\(Int(field.range.upperBound))"
            let group = field == .radius || field == .randomDelay ? engine.t("高级设置", "Advanced") : engine.t("通用设置", "General")
            return "\(group) · \(field.label(engine)) · \(limits)" + engine.t("，最多两位小数", ", up to two decimals")
        }
        return point.isValid ? nil : engine.t("请检查数值范围。", "Check value ranges.")
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(0..<2) { index in
                        Button { tab = index } label: {
                            Text(index == 0 ? engine.t("通用设置", "General") : engine.t("高级设置", "Advanced"))
                                .frame(maxWidth: .infinity)
                        }.buttonStyle(ClickButtonStyle(tab == index ? .segment : .ghost))
                            .accessibilityAddTraits(tab == index ? .isSelected : [])
                    }
                }.padding(3).background(ClickerTheme.subtle, in: ClickerTheme.panel)
                if tab == 0 { general } else { advanced }
                if let validationError {
                    Text(validationError).font(.callout).foregroundStyle(.red)
                } else if engine.paused && point != draft.original {
                    Text(engine.t("保存修改将重置暂停进度。", "Saving changes will reset paused progress.")).foregroundStyle(ClickerTheme.warning)
                }
            }.frame(maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, 20).padding(.vertical, 12).disabled(engine.running)
            Divider()
            HStack(spacing: 8) {
                Button(role: .destructive) { engine.deletePoint(point.id) } label: {
                    Label(engine.t("删除位置", "Delete target"), systemImage: "trash").foregroundStyle(.red)
                }.buttonStyle(ClickButtonStyle(.ghost)).disabled(engine.plan.points.count <= 1 || engine.running)
                Spacer()
                Button { close() } label: { Text(engine.t("取消", "Cancel")).frame(width: 52) }.keyboardShortcut(.cancelAction).buttonStyle(ClickButtonStyle(.outline))
                Button(engine.t("保存", "Save")) { engine.updatePoint(point); close() }
                    .keyboardShortcut(.defaultAction).buttonStyle(ClickButtonStyle(.primary)).disabled(!draft.canSave || engine.running)
            }.padding(.horizontal, 20).padding(.vertical, 10)
        }.frame(width: Self.contentSize.width, height: Self.contentSize.height).background(ClickerTheme.canvas).tint(ClickerTheme.accent)
    }

    @ViewBuilder private var general: some View {
        VStack(spacing: 12) {
            SwitchRow(title: engine.t("使用全局延迟、按住时长和半径", "Use global delay, hold and radius"), value: $draft.point.inheritsDefaults)
                .frame(height: 32)
            field(.delay)
            field(.hold)
            HStack(spacing: 6) {
                let title = engine.t("重复次数", "Repetitions")
                Text(title)
                Spacer()
                TextField(title, text: $draft.repetitionText)
                    .labelsHidden().focused($editingCount)
                    .numberField(invalid: draft.invalidRepetitions, focused: editingCount)
                Text(engine.t("次", "×")).foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
            }
            HStack {
                Text(engine.t("屏幕坐标", "Screen position"))
                Spacer()
                Text(verbatim: "\(Int(point.x)), \(Int(point.y))").monospacedDigit()
            }.frame(height: 32)
        }.formCard()
        Text(engine.t("拖动桌面上的编号靶点可调整位置。", "Drag the numbered desktop target to change its position."))
            .font(.callout).foregroundStyle(ClickerTheme.muted)
    }

    @ViewBuilder private var advanced: some View {
        VStack(spacing: 12) {
            ChoiceMenu(title: engine.t("点击类型", "Click type"), selection: $draft.point.kind,
                       choices: ClickKind.allCases.map { ($0, engine.kindName($0)) })
            field(.radius)
            field(.randomDelay)
        }.formCard()
        Text(engine.t("半径为 0 时精确点击。随机延迟后至少等待 1 ms。", "A radius of 0 clicks the exact position. Randomized delays are at least 1 ms."))
            .font(.callout).foregroundStyle(ClickerTheme.muted)
    }
}
