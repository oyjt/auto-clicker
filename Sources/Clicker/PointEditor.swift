import SwiftUI
import ClickerCore

final class PointDraft: ObservableObject {
    let original: ClickPoint
    @Published var point: ClickPoint
    init(_ point: ClickPoint) { original = point; self.point = point }
}

struct PointEditor: View {
    @ObservedObject var engine: ClickEngine
    @ObservedObject var draft: PointDraft
    private var point: ClickPoint { draft.point }
    let close: () -> Void
    private func setting(_ key: WritableKeyPath<ClickPoint, Double>) -> Binding<Double> {
        Binding(get: { engine.plan.resolved(point)[keyPath: key] },
                set: { draft.point[keyPath: key] = $0 })
    }
    @State private var tab = 0
    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                Form {
                    Toggle(engine.t("使用全局延迟、按住时长和半径", "Use global delay, hold and radius"), isOn: $draft.point.inheritsDefaults)
                    NumberRow(title: engine.t("点击前延迟", "Delay before click"), value: setting(\.delay), unit: "ms", range: ClickPoint.delayRange)
                        .disabled(point.inheritsDefaults)
                    NumberRow(title: engine.t("按住时长", "Hold duration"), value: setting(\.hold), unit: "ms", range: ClickPoint.holdRange)
                        .disabled(point.inheritsDefaults)
                    HStack {
                        Text(engine.t("重复次数", "Repetitions")); Spacer()
                        TextField("1", value: $draft.point.repetitions, format: .number.grouping(.never)).labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 95)
                    }
                    Text(engine.t("重复次数为 1–100,000；延迟不含按住时长。", "Repeat 1–100,000 times. Delay excludes hold duration.")).font(.caption).foregroundStyle(.secondary)
                    LabeledContent(engine.t("坐标（屏幕点）", "Position (screen points)"), value: "\(Int(point.x)), \(Int(point.y))")
                    Text(engine.t("拖动桌面上的编号靶点以调整位置。", "Drag the numbered desktop target to change its position.")).font(.caption).foregroundStyle(.secondary)
                }.formStyle(.grouped).tabItem { Text(engine.t("通用设置", "General")) }.tag(0)
                Form {
                    Picker(engine.t("点击类型", "Click type"), selection: $draft.point.kind) {
                        ForEach(ClickKind.allCases, id: \.self) { kind in Text(engine.kindName(kind)).tag(kind) }
                    }
                    NumberRow(title: engine.t("位置随机半径", "Position radius"), value: setting(\.radius), unit: "pt", range: ClickPoint.radiusRange)
                        .disabled(point.inheritsDefaults)
                    Text(engine.t("以靶心为中心，在圆形范围内随机点击。0 为精确位置。", "Randomize within a circle around the target. 0 clicks the exact position.")).font(.caption).foregroundStyle(.secondary)
                    NumberRow(title: engine.t("随机延迟 ±", "Random delay ±"), value: $draft.point.randomDelay, unit: "ms", range: ClickPoint.randomDelayRange)
                    Text(engine.t("在点击前延迟上随机加减此值，最短为 1 ms。", "Added to or subtracted from the delay, with a minimum of 1 ms.")).font(.caption).foregroundStyle(.secondary)
                    Button(engine.t("删除此位置", "Delete this target"), role: .destructive) { engine.deletePoint(point.id) }
                        .disabled(engine.plan.points.count <= 1 || engine.running)
                }.formStyle(.grouped).tabItem { Text(engine.t("高级设置", "Advanced")) }.tag(1)
            }.padding(16).disabled(engine.running)
            Divider()
            HStack {
                if !point.isValid { Text(engine.t("请检查数值范围", "Check the value ranges")).font(.caption).foregroundStyle(.red) }
                Spacer()
                Button(engine.t("取消", "Cancel")) { close() }.keyboardShortcut(.cancelAction)
                Button(engine.t("保存", "Save")) { engine.updatePoint(point); close() }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).disabled(!point.isValid || engine.running)
            }.padding(16)
        }.frame(width: 440, height: 440).tint(ClickerTheme.accent)
    }
}
