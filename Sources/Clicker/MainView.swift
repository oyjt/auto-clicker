import AppKit
import SwiftUI
import ClickerCore

struct MainView: View {
    @ObservedObject var engine: ClickEngine
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var expanded = false
    @State private var help = false
    @State private var confirm = false
    @State private var reset = false
    @FocusState private var editingDelay: Bool
    @State private var keyboardMonitor: Any?
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if engine.needsRecovery {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(engine.t("无法读取点击配置", "Cannot read click settings"), systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                            Text(engine.t("原数据已保留。重置前不会保存修改或执行点击。", "Original data kept. Saving and clicking are disabled until reset."))
                            Button(engine.t("备份并重置…", "Back up and reset…")) { reset = true }
                                .alert(engine.t("备份原数据并保存当前配置？", "Back up original data and save current settings?"), isPresented: $reset) {
                                    Button(engine.t("取消", "Cancel"), role: .cancel) {}
                                    Button(engine.t("备份并重置", "Back up and reset")) { engine.confirmRecovery() }
                                }
                        }
                    }
                    Picker(engine.t("点击模式", "Click mode"), selection: Binding(get: { engine.followsPointer }, set: { follow in
                        if engine.overlays?.finishEditing() != false { engine.followsPointer = follow }
                    })) {
                        Text(engine.t("固定位置", "Fixed targets")).tag(false)
                        Text(engine.t("跟随鼠标", "Follow pointer")).tag(true)
                    }.pickerStyle(.segmented).labelsHidden().disabled(engine.running)
                    VStack(alignment: .leading, spacing: 14) {
                        if engine.trusted || engine.running { runCard } else { permission }
                    }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                    if engine.followsPointer {
                        pointer
                    } else { TargetListView(engine: engine) }
                    Divider()
                    DisclosureGroup(engine.t("默认点击参数", "Default click settings"), isExpanded: $expanded) {
                        timing.padding(.top, 10)
                    }.font(.headline)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: expanded)
                }.padding(22).frame(maxWidth: 660).frame(maxWidth: .infinity)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: engine.followsPointer)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: engine.plan.points.count)
            }
            .onChange(of: engine.selection) { id in
                if let id, !engine.followsPointer { proxy.scrollTo(id) }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: 470, minHeight: 440)
        .tint(ClickerTheme.accent)
        .background(PermissionWindow(engine: engine))
        .onAppear {
            engine.applyAppearance()
            if keyboardMonitor == nil {
                keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard event.charactersIgnoringModifiers?.lowercased() == "z", event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                          event.window?.identifier?.rawValue == "main", !(event.window?.firstResponder is NSTextView),
                          engine.canUndoDelete else { return event }
                    engine.undoDelete()
                    return nil
                }
            }
            engine.openMain = { openWindow(id: "main") }
            engine.openSettings = { openWindow(id: "preferences") }
        }
        .onDisappear {
            if let keyboardMonitor { NSEvent.removeMonitor(keyboardMonitor) }
            keyboardMonitor = nil
        }
        .alert(engine.t("需要留意", "Attention"), isPresented: Binding(get: { engine.message != nil && !engine.recording }, set: { if !$0 { engine.message = nil } })) {
            if !engine.trusted { Button(engine.t("打开系统设置", "Open System Settings")) { engine.requestPermission() } }
            Button(engine.t("好", "OK"), role: .cancel) { engine.message = nil }
        } message: { Text(engine.message ?? "") }
    }

    private var header: some View {
        HStack {
            Text(engine.t("点击工作台", "Workspace")).font(.title2.weight(.semibold))
            Spacer()
            Button(engine.enabled
                ? engine.t("关闭操作栏", "Close controls")
                : engine.t("显示操作栏", "Show controls")) { engine.setEnabled(!engine.enabled) }
                .help(engine.enabled ? engine.t("关闭操作栏并清空本次进度", "Close controls and clear run progress") : engine.t("显示操作栏", "Show controls"))
            Button { engine.overlays?.showSettings() } label: {
                Label(engine.t("应用设置", "Settings"), systemImage: "gearshape").labelStyle(.iconOnly)
            }.help(engine.t("应用设置 ⌘,", "Settings ⌘,"))
        }
    }

    private var pointer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(engine.t("移到目标上，用快捷键开始", "Move to the target and use the shortcut"), systemImage: "cursorarrow")
                .font(.headline)
            Text(engine.t("按钮启动倒计时：\(engine.delaySeconds) 秒。快捷键立即开始。", "Button countdown: \(engine.delaySeconds)s. Shortcuts start immediately."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(engine.t("延迟 \(engine.plan.defaultDelay.formatted()) ms · 按住 \(engine.plan.defaultHold.formatted()) ms", "Delay \(engine.plan.defaultDelay.formatted()) ms · Hold \(engine.plan.defaultHold.formatted()) ms"))
        }
    }

    @ViewBuilder private var permission: some View {
        Label(engine.t("需要辅助功能权限", "Allow Accessibility"), systemImage: "lock").font(.headline)
        Text(engine.t("用于发送鼠标点击，无需录屏权限。", "Used to send clicks. No screen recording required.")).foregroundStyle(.secondary)
        HStack {
            Button(engine.t("打开系统设置", "Open System Settings")) { engine.requestPermission() }.buttonStyle(.borderedProminent)
            Button(engine.t("重新检测", "Check again")) { engine.refreshPermission(); help = !engine.trusted }
        }
        DisclosureGroup(engine.t("已开启仍无法点击？", "Already enabled?"), isExpanded: $help) {
            InstallationHelp(engine: engine)
            Text(engine.t("更新后可能仍保留旧授权。退出应用，移除旧条目，再添加当前副本：", "After updating, quit the app, remove the old entry and add this copy:") + "\n" + Bundle.main.bundlePath)
                .font(.caption).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cycles: String {
        if let seconds = engine.plan.duration { return engine.t("定时 \(seconds) 秒", "Timer · \(seconds)s") }
        return engine.plan.cycles == 0 ? engine.t("持续循环", "Until stopped") : engine.t("循环 \(engine.plan.cycles) 轮", "\(engine.plan.cycles) cycles")
    }

    private var elapsedLabel: some View {
        Text((engine.remaining == nil ? "" : engine.t("剩余 ", "Left ")) + engine.clockText).monospacedDigit()
    }

    private var statusIcon: String {
        switch engine.phase {
        case .ready: return "cursorarrow.click"
        case .countdown: return "timer"
        case .clicking: return "play.circle.fill"
        case .paused: return "pause.circle.fill"
        case .finished: return "checkmark.circle.fill"
        }
    }

    private var progressText: Text {
        let count = Text(engine.completedClicks.formatted()).fontWeight(.medium)
        let rounds = Text(engine.completedCycles.formatted()).fontWeight(.medium)
        let actions = Text(engine.t("已执行 ", "")) + count + Text(engine.t(" 次", engine.completedClicks == 1 ? " action" : " actions"))
        if engine.plan.cycles == 0 && (engine.followsPointer || (engine.activeCount == 1 && engine.plan.points.first(where: { !$0.disabled })?.repetitions == 1)) {
            return actions
        }
        return actions + Text(engine.t(" · 完成 ", " · ")) + rounds + Text(engine.t(" 轮", engine.completedCycles == 1 ? " cycle" : " cycles"))
    }

    @ViewBuilder private var runCard: some View {
        HStack {
            Label(engine.statusTitle, systemImage: statusIcon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(engine.paused ? Color.orange : engine.phase == .ready ? Color.secondary : ClickerTheme.accent)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: statusIcon)
            Spacer()
            Group {
                if engine.phase == .clicking {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in elapsedLabel }
                } else if engine.phase != .ready { elapsedLabel }
            }.font(.system(size: 14))
        }
        Group {
            if engine.phase != .ready {
                progressText
                if let hint = engine.pauseHint { Text(hint).font(.caption) }
            } else {
                Text((engine.followsPointer ? engine.t("左键单击", "Left click") : engine.t("\(engine.activeCount) 个启用位置", engine.activeCount == 1 ? "1 active target" : "\(engine.activeCount) active targets")) + " · " + cycles)
            }
        }.foregroundStyle(.secondary).monospacedDigit()
        HStack(spacing: 10) {
            Button { engine.toggleRunning(fromButton: true) } label: {
                Label(engine.runActionTitle, systemImage: engine.runSymbol)
                    .id(engine.runSymbol).transition(.opacity)
            }.buttonStyle(RunButtonStyle(primary: true))
                .disabled(!engine.hasTargets).opacity(engine.hasTargets ? 1 : 0.45)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: engine.runSymbol)
            if engine.running || engine.paused {
                Button { engine.stop() } label: {
                    Label(engine.t("停止", "Stop"), systemImage: "stop.fill")
                }.buttonStyle(RunButtonStyle(primary: false))
                    .help(engine.stopHelp).accessibilityLabel(engine.stopHelp)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(engine.runKeyAvailable ? engine.runKey.value : engine.t("快捷键不可用", "Shortcut unavailable")).font(.system(size: 12, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                if engine.running && engine.globalEscapeAvailable { Text(engine.t("Esc 停止", "Esc to stop")).font(.caption) }
                else if engine.running { Text(engine.t("Esc 不可用", "Esc unavailable")).font(.caption).foregroundStyle(.orange) }
                else if engine.holdToRun { Text(engine.t("按住运行", "Hold to run")).font(.caption) }
            }.foregroundStyle(.secondary)
        }
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: 12) {
            if engine.paused {
                Label(engine.t("修改点击参数将重置当前进度。", "Changing click settings will reset progress."), systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text(engine.t("新位置和跟随鼠标使用全局参数。自定义位置保持独立。", "New targets and pointer mode use global settings. Custom targets stay independent.")).font(.caption).foregroundStyle(.secondary)
            let rates = [1, 5, 10, 20]
            let preset = rates.first { engine.delay(for: $0) == engine.plan.defaultDelay }
            Picker(engine.t("每秒约", "Actions/s ≈"), selection: Binding(
                get: { editingDelay ? 0 : (preset ?? 0) },
                set: { rate in
                    engine.commitField?()
                    editingDelay = rate == 0
                    if let delay = engine.delay(for: rate) { engine.plan.defaultDelay = delay }
                }
            )) {
                ForEach(rates, id: \.self) { rate in
                    Text(String(rate)).tag(rate).disabled(engine.delay(for: rate) == nil)
                }
                Text(engine.t("自定义", "Custom")).tag(0)
            }.pickerStyle(.segmented)
            NumberRow(title: engine.t("点击前延迟", "Delay before click"), value: $engine.plan.defaultDelay, unit: "ms", range: ClickPoint.delayRange, workspace: engine)
                .focused($editingDelay)
            NumberRow(title: engine.t("按住时长", "Hold duration"), value: $engine.plan.defaultHold, unit: "ms", range: ClickPoint.holdRange, workspace: engine)
            if engine.plan.isValid {
                let speed = 1000 / (engine.plan.defaultDelay + engine.plan.defaultHold)
                let estimate = speed.formatted(.number.precision(.significantDigits(1...3)))
                Text(engine.t("默认单击约每秒 \(estimate) 次", "Default single click ≈ \(estimate) actions/s"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !engine.followsPointer {
                DisclosureGroup(engine.t("高级设置", "Advanced")) {
                    NumberRow(title: engine.t("位置随机半径", "Position radius"), value: $engine.plan.defaultRadius, unit: "pt", range: ClickPoint.radiusRange, workspace: engine)
                }
            }
            Divider()
            HStack {
                Picker(engine.t("结束条件", "Stop after"), selection: Binding(
                    get: { engine.plan.stopCondition }, set: engine.setStopCondition
                )) {
                    Text(engine.t("持续循环", "Until stopped")).tag(ClickPlan.StopCondition.continuous)
                    Text(engine.t("指定轮数", "Cycles")).tag(ClickPlan.StopCondition.cycles)
                    Text(engine.t("指定时长", "Duration")).tag(ClickPlan.StopCondition.duration)
                }
                if engine.plan.duration != nil {
                    ValidatedNumber(engine: engine, title: engine.t("时长", "Duration"),
                                    value: Binding(get: { engine.plan.duration ?? 300 }, set: { engine.plan.duration = $0 }),
                                    range: ClickPlan.durationRange, format: IntegerFormatStyle<Int>.number.grouping(.never))
                        .frame(width: 76)
                    Text(engine.t("秒", "sec"))
                } else if engine.plan.cycles != 0 {
                    ValidatedNumber(engine: engine, title: engine.t("轮数", "Cycles"), value: $engine.plan.cycles,
                                    range: ClickPlan.fixedCyclesRange, format: IntegerFormatStyle<Int>.number.grouping(.never))
                        .frame(width: 86)
                }
            }
            if engine.plan.duration != nil {
                HStack {
                    ForEach([1, 5, 10], id: \.self) { minutes in
                        Button(engine.t("\(minutes) 分钟", "\(minutes) min")) {
                            engine.commitField?()
                            engine.plan.duration = minutes * 60
                        }
                    }
                }
            }
            if !engine.followsPointer {
                Button(engine.t("应用到现有 \(engine.plan.points.count) 个位置…", "Apply to existing targets (\(engine.plan.points.count))…")) { confirm = true }
                    .disabled(!engine.plan.isValid)
                    .alert(engine.t("让所有位置跟随全局延迟、按住时长和半径？", "Link delay, hold and radius for all targets to global settings?"), isPresented: $confirm) {
                        Button(engine.t("取消", "Cancel"), role: .cancel) {}
                        Button(engine.t("应用", "Apply")) { engine.applyDefaults() }
                    }
            }
        }.font(.body).padding(16).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            .disabled(engine.running)
    }
}

// Track the actual windows, including SwiftUI windows recreated after closing.
struct PermissionWindow: NSViewRepresentable {
    let engine: ClickEngine

    final class Observer: NSView {
        weak var engine: ClickEngine?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { engine?.observePermissionWindow(window) }
        }
    }

    func makeNSView(context: Context) -> Observer {
        let view = Observer()
        view.engine = engine
        return view
    }

    func updateNSView(_ view: Observer, context: Context) {}
}
