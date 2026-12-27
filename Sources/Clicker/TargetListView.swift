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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(engine.t("点击位置", "Targets")).font(.system(size: 14, weight: .semibold))
                Text(String(engine.plan.points.count)).foregroundStyle(ClickerTheme.muted).monospacedDigit()
                if engine.canUndoDelete {
                    Button { engine.undoDelete() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 28, height: 28).contentShape(Rectangle()) }
                        .buttonStyle(HoverButtonStyle())
                        .help(engine.t("撤销删除位置 (⌘Z)", "Undo delete (⌘Z)"))
                        .accessibilityLabel(engine.t("撤销删除位置", "Undo delete"))
                }
                Spacer()
                Text(engine.captureKeyAvailable ? engine.captureKey.value + engine.t(" 在指针处添加", " at pointer") : engine.t("取点快捷键不可用", "Capture shortcut unavailable"))
                    .font(.caption).foregroundStyle(ClickerTheme.muted).lineLimit(1)
                Button { engine.addPoint() } label: { Label(engine.t("添加位置", "Add target"), systemImage: "plus") }
                    .buttonStyle(ClickButtonStyle(.outline))
                    .disabled(!engine.canAddPoint)
            }
            VStack(spacing: 8) {
                ForEach(Array(engine.plan.points.enumerated()), id: \.element.id) { index, point in
                    targetRow(engine.plan.resolved(point), number: index + 1)
                        .id(point.id)
                }
            }
            Text(instructions).font(.system(size: 12)).foregroundStyle(ClickerTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var instructions: String {
        if engine.running {
            return engine.t("暂停后可编辑位置和调整顺序。", "Pause to edit or reorder targets.")
        }
        if engine.plan.points.count > 1 {
            return engine.t("拖动排序 · 双击编辑 · 更多菜单可停用或移动位置", "Drag to reorder · Double-click to edit · More to disable or move")
        }
        if engine.plan.points.first?.disabled == true {
            return engine.t("启用位置后即可调整靶点。", "Enable the target to reposition it.")
        }
        if let point = engine.plan.points.first, engine.unavailable(point) {
            if engine.canConfirm(point) {
                return engine.t("请先确认位置，再拖动靶点调整。", "Confirm the position before dragging the target.")
            }
            return engine.t("请点击「移至此屏」或恢复原显示器布局。", "Choose Move here or restore the previous display layout.")
        }
        if !engine.enabled {
            return engine.t("点击「显示操作栏」，拖动桌面上的 1 号靶点调整位置。", "Choose Show controls, then drag target 1 on the desktop.")
        }
        if !engine.targetsVisible {
            return engine.t("点击操作栏的眼睛图标显示靶点，再拖动调整位置。", "Show targets with the eye icon on the toolbar, then drag target 1.")
        }
        return engine.t("拖动桌面上的 1 号靶点调整位置 · 双击列表行编辑", "Drag target 1 on the desktop · Double-click the row to edit")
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

    @ViewBuilder private func actions(_ point: ClickPoint, number: Int) -> some View {
        Button(engine.t("编辑参数…", "Edit target…")) { engine.overlays?.edit(point.id) }
        Button(point.disabled ? engine.t("启用", "Enable") : engine.t("停用", "Disable")) { engine.togglePoint(point.id) }
        Button(engine.t("上移", "Move up")) { engine.moveTarget(point.id, up: true) }.disabled(number == 1)
        Button(engine.t("下移", "Move down")) { engine.moveTarget(point.id, up: false) }.disabled(number == engine.plan.points.count)
        Button(engine.t("移到最前", "Move to first")) { engine.reorder(point.id, before: engine.plan.points.first?.id) }
        Button(engine.t("移到最后", "Move to last")) { engine.reorder(point.id, before: nil) }
        Divider()
        Button(engine.t("删除位置", "Delete target"), role: .destructive) { engine.deletePoint(point.id) }
            .disabled(engine.plan.points.count == 1)
    }

    private func targetRow(_ point: ClickPoint, number: Int) -> some View {
        let selected = !point.disabled && engine.selection == point.id
        let warning = !point.disabled && engine.unavailable(point)
        return HStack(spacing: 8) {
            if engine.plan.points.count > 1 {
                DragGrip().foregroundStyle(ClickerTheme.muted)
                    .frame(width: 18, height: 32).contentShape(Rectangle())
                    .accessibilityLabel(engine.t("拖动排序", "Drag to reorder"))
                    .help(engine.t("拖动排序", "Drag to reorder"))
                    .actionCursor(engine.running ? nil : .openHand)
                    .draggable(TargetDrag(id: point.id)).allowsHitTesting(!engine.running).opacity(engine.running ? 0.45 : 1)
            }
            HStack(spacing: 10) {
                Text("\(number)").font(.system(size: 15, weight: .medium, design: .rounded))
                    .frame(width: 32, height: 32)
                    .foregroundStyle(warning ? ClickerTheme.warning : ClickerTheme.accent)
                    .background((warning ? Color.orange : ClickerTheme.green).opacity(engine.running ? 0.20 : 0.09), in: ClickerTheme.control)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(engine.kindName(point.kind)).font(.system(size: 13, weight: .semibold))
                        if point.disabled {
                            Text(engine.t("已停用", "Off")).font(.caption).foregroundStyle(ClickerTheme.muted)
                        } else if engine.canConfirm(point) {
                            Text(engine.t("待确认", "Unverified")).font(.caption).foregroundStyle(.orange)
                        } else if engine.unavailable(point) {
                            Text(engine.t("屏幕不匹配", "Display changed")).font(.caption).foregroundStyle(.orange)
                        } else if !point.inheritsDefaults {
                            Text(engine.t("自定义", "Custom")).font(.caption).foregroundStyle(ClickerTheme.muted)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(ClickerTheme.subtle, in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    Text(engine.canConfirm(point) ? "X \(Int(point.x)) · Y \(Int(point.y))" : targetSummary(point))
                        .font(.system(size: 12)).foregroundStyle(ClickerTheme.muted)
                }
                Spacer()
                if !point.disabled && engine.canConfirm(point) {
                    Button(engine.t("确认位置", "Confirm")) {
                        engine.movePoint(point.id, to: CGPoint(x: point.x, y: point.y))
                        engine.overlays?.refresh()
                    }.buttonStyle(ClickButtonStyle(.outline, height: 28)).disabled(engine.running)
                    .help(engine.t("在当前屏幕上保留坐标", "Keep coordinates on the current display") + " (\(Int(point.x)), \(Int(point.y)))")
                } else if !point.disabled && engine.unavailable(point) {
                    Button(engine.t("移至此屏", "Move here")) { engine.relocate(point.id) }.buttonStyle(ClickButtonStyle(.outline, height: 28)).disabled(engine.running)
                } else {
                    Text(verbatim: "\(Int(point.x)), \(Int(point.y))").font(.system(size: 11, design: .monospaced)).foregroundStyle(ClickerTheme.muted).monospacedDigit()
                }
            }
            .contentShape(Rectangle())
            .opacity(point.disabled ? 0.6 : 1)
            .help(engine.running ? "" : engine.t("双击编辑位置", "Double-click to edit target"))
            .onTapGesture(count: 2) { engine.overlays?.edit(point.id) }
            .onTapGesture { if !engine.running { engine.selection = point.id } }
            .accessibilityAddTraits(selected ? .isSelected : [])
            targetActions(point, number: number)
        }.padding(.horizontal, 12).padding(.vertical, 12).frame(minHeight: 64)
        .background(ClickerTheme.green.opacity(selected ? 0.07 : engine.highlightedPoint == point.id ? 0.05 : 0), in: ClickerTheme.panel)
        .clickPanel(selected: selected, highlighted: engine.highlightedPoint == point.id, warning: warning)
        .contentShape(Rectangle())
        .contextMenu { if !engine.running { actions(point, number: number) } }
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

    func targetActions(_ point: ClickPoint, number: Int, hovered: Bool = false) -> some View {
        HStack(spacing: 6) {
            if point.disabled {
                Button(engine.t("启用", "Enable")) { engine.togglePoint(point.id) }
                    .buttonStyle(ClickButtonStyle(.outline, height: 28))
            } else {
                let edit = engine.t("编辑参数", "Edit target")
                let remove = engine.t("删除位置", "Remove target")
                Button { engine.overlays?.edit(point.id) } label: { Image(systemName: "pencil") }
                    .buttonStyle(TargetActionStyle(color: ClickerTheme.accent, hovered: hovered))
                    .help(edit).accessibilityLabel(edit + " \(number)")
                Button { engine.deletePoint(point.id) } label: { Image(systemName: "trash") }
                    .buttonStyle(TargetActionStyle(color: .red, hovered: hovered))
                    .help(engine.plan.points.count == 1 ? engine.t("至少保留一个位置", "Keep at least one target") : remove).accessibilityLabel(remove + " \(number)")
                    .disabled(engine.plan.points.count == 1)
            }
            Menu { actions(point, number: number) } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.button).menuIndicator(.hidden)
            .buttonStyle(TargetActionStyle(color: .primary, hoverOpacity: ClickerTheme.neutralHoverOpacity, hovered: hovered))
            .help(engine.t("更多操作", "More actions"))
            .accessibilityLabel(engine.t("位置 \(number) 的更多操作", "More actions for target \(number)"))
            .accessibilityActions {
                if !engine.running && number > 1 {
                    Button(engine.t("上移", "Move up")) { engine.moveTarget(point.id, up: true) }
                }
                if !engine.running && number < engine.plan.points.count {
                    Button(engine.t("下移", "Move down")) { engine.moveTarget(point.id, up: false) }
                }
            }
        }.disabled(engine.running)
    }
}

private struct TargetActionStyle: ButtonStyle {
    let color: Color
    var hoverOpacity = 0.11
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let active = enabled && (hovered || configuration.isPressed)
        return configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(enabled ? (active ? color : Color.secondary) : Color(nsColor: .disabledControlTextColor))
            .frame(width: 28, height: 28)
            .background(color.opacity(active ? (configuration.isPressed ? hoverOpacity * 2 : hoverOpacity) : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .actionCursor()
            .onHover { hovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
    }
}
