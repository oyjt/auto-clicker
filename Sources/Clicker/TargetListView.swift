import AppKit
import SwiftUI
import ClickerCore
import UniformTypeIdentifiers

private struct TargetDrag: Codable, Transferable {
    let id: UUID
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: UTType(exportedAs: "local.autoclicker.mac.target", conformingTo: .data))
            .visibility(.ownProcess)
    }
}

struct TargetListView: View {
    @ObservedObject var engine: ClickEngine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropTarget: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(engine.t("点击位置", "Targets")).font(.headline)
                if engine.canUndoDelete {
                    Button { engine.undoDelete() } label: { Image(systemName: "arrow.uturn.backward") }
                        .help(engine.t("撤销删除位置 (⌘Z)", "Undo delete (⌘Z)"))
                        .accessibilityLabel(engine.t("撤销删除位置", "Undo delete"))
                }
                Spacer()
                Button { engine.addPoint() } label: { Label(engine.t("添加位置", "Add target"), systemImage: "plus") }
                    .disabled(!engine.canAddPoint)
            }
            if engine.activeCount == 0 {
                Text(engine.t("所有位置已停用。右键点击位置即可启用。", "All targets are off. Right-click a target to enable it.")).foregroundStyle(.orange)
            }
            VStack(spacing: 0) {
                ForEach(Array(engine.plan.points.enumerated()), id: \.element.id) { index, point in
                    if index > 0 { Divider().padding(.leading, 64) }
                    targetRow(engine.plan.resolved(point), number: index + 1)
                        .id(point.id)
                }
            }.background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            Text((engine.captureKeyAvailable ? engine.captureKey.value + engine.t(" 在指针处添加", " to add at pointer") : engine.t("取点快捷键不可用", "Capture shortcut unavailable")) + engine.t(" · 拖动标记定位，双击标记或列表行编辑", " · Drag to move · Double-click a marker or row to edit"))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func dropZone(before next: UUID?, number: Int, after: Bool) -> some View {
        let zone = after ? number : -number
        return Color.clear.contentShape(Rectangle())
            .overlay(alignment: after ? .bottom : .top) {
                if dropTarget == zone { Rectangle().fill(ClickerTheme.accent).frame(height: 2) }
            }
            .dropDestination(for: TargetDrag.self) { items, _ in
                accept(items, before: next)
            } isTargeted: { active in
                if active { dropTarget = zone } else if dropTarget == zone { dropTarget = nil }
            }
    }

    private func accept(_ items: [TargetDrag], before next: UUID?) -> Bool {
        dropTarget = nil
        guard let id = items.first?.id, id != next, !engine.running,
              engine.plan.points.contains(where: { $0.id == id }) else { return false }
        engine.reorder(id, before: next)
        return true
    }

    private func targetSummary(_ point: ClickPoint) -> String {
        let delay = point.delay.formatted()
        let hold = point.hold.formatted()
        let detail = point.repetitions > 1
            ? engine.t("重复 \(point.repetitions) 次", "Repeat \(point.repetitions)×")
            : engine.t("按住 \(hold) ms", "Hold \(hold) ms")
        return engine.t("延迟 \(delay) ms", "Delay \(delay) ms") + " · " + detail
    }

    private func targetRow(_ point: ClickPoint, number: Int) -> some View {
        let selected = !engine.running && engine.selection == point.id
        return HStack(spacing: 8) {
            if !engine.running && engine.plan.points.count > 1 {
                Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    .frame(width: 18, height: 32).contentShape(Rectangle())
                    .help(engine.t("拖动排序", "Drag to reorder"))
                    .draggable(TargetDrag(id: point.id))
            }
            HStack(spacing: 10) {
                Text("\(number)").font(.system(size: 15, weight: .medium, design: .rounded))
                    .frame(width: 32, height: 32)
                    .foregroundStyle(ClickerTheme.accent)
                    .background(ClickerTheme.green.opacity(engine.running ? 0.20 : 0.09), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(engine.kindName(point.kind)).font(.system(size: 13, weight: .medium))
                        if engine.canConfirm(point) {
                            Text(engine.t("待确认", "Unverified")).font(.caption).foregroundStyle(.orange)
                        } else if engine.unavailable(point) {
                            Text(engine.t("屏幕不匹配", "Display changed")).font(.caption).foregroundStyle(.orange)
                        } else if point.disabled {
                            Text(engine.t("已停用", "Off")).font(.caption).foregroundStyle(.secondary)
                        } else if !point.inheritsDefaults {
                            Text(engine.t("自定义", "Custom")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(engine.canConfirm(point) ? "X \(Int(point.x)) · Y \(Int(point.y))" : targetSummary(point))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                if engine.canConfirm(point) {
                    Button(engine.t("确认位置", "Confirm")) {
                        engine.movePoint(point.id, to: CGPoint(x: point.x, y: point.y))
                        engine.overlays?.refresh()
                    }.disabled(engine.running)
                    .help(engine.t("在当前屏幕上保留坐标", "Keep coordinates on the current display") + " (\(Int(point.x)), \(Int(point.y)))")
                } else if engine.unavailable(point) {
                    Button(engine.t("移至此屏", "Move here")) { engine.relocate(point.id) }.disabled(engine.running)
                } else {
                    Text(verbatim: "\(Int(point.x)), \(Int(point.y))").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .contentShape(Rectangle())
            .opacity(point.disabled ? 0.6 : 1)
            .onTapGesture(count: 2) { engine.overlays?.edit(point.id) }
            .onTapGesture { if !engine.running { engine.selection = point.id } }
            .accessibilityAddTraits(selected ? .isSelected : [])
            HStack(spacing: 6) {
                let edit = engine.t("编辑参数", "Edit target")
                let remove = engine.t("删除位置", "Remove target")
                Button { engine.overlays?.edit(point.id) } label: { Image(systemName: "pencil") }
                    .buttonStyle(TargetActionStyle(color: ClickerTheme.accent))
                    .help(edit).accessibilityLabel(edit + " \(number)")
                Button { engine.deletePoint(point.id) } label: { Image(systemName: "trash") }
                    .buttonStyle(TargetActionStyle(color: .red))
                    .help(engine.plan.points.count == 1 ? engine.t("至少保留一个位置", "Keep at least one target") : remove).accessibilityLabel(remove + " \(number)")
                    .disabled(engine.plan.points.count == 1)
            }.disabled(engine.running)
        }.padding(.horizontal, 16).padding(.vertical, 14)
        .background(ClickerTheme.green.opacity(selected ? 0.15 : engine.highlightedPoint == point.id ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
        .contextMenu {
            if !engine.running {
                Button(engine.t("编辑参数…", "Edit target…")) { engine.overlays?.edit(point.id) }
                Button(point.disabled ? engine.t("启用", "Enable") : engine.t("停用", "Disable")) { engine.togglePoint(point.id) }
                Button(engine.t("移到最前", "Move to first")) { engine.reorder(point.id, before: engine.plan.points.first?.id) }
                Button(engine.t("移到最后", "Move to last")) { engine.reorder(point.id, before: nil) }
                Divider()
                Button(engine.t("删除位置", "Delete target"), role: .destructive) { engine.deletePoint(point.id) }
                    .disabled(engine.plan.points.count == 1)
            }
        }
        .background {
            if !engine.running {
                VStack(spacing: 0) {
                    dropZone(before: point.id, number: number, after: false)
                    dropZone(before: engine.plan.points.dropFirst(number).first?.id, number: number, after: true)
                }
            }
        }
        .onHover { engine.highlight(point.id, active: $0) }
        .onDisappear { engine.highlight(point.id, active: false) }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: engine.highlightedPoint == point.id)
    }

}

private struct TargetActionStyle: ButtonStyle {
    let color: Color
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let active = enabled && (hovered || configuration.isPressed)
        return configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(enabled ? (active ? color : Color.secondary) : Color(nsColor: .disabledControlTextColor))
            .frame(width: 28, height: 28)
            .background(color.opacity(active ? (configuration.isPressed ? 0.22 : 0.11) : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
    }
}
