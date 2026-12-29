import AppKit
import SwiftUI
import ClickerCore

private struct WorkspaceScrolled: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct MainView: View {
    static func initialSize(followsPointer: Bool) -> CGSize {
        CGSize(width: 520, height: followsPointer ? 370 : 480)
    }
    static let minimumSize = CGSize(width: 470, height: 360)

    @ObservedObject var engine: ClickEngine
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var expanded = false
    @State var help = false
    var installationURL = Bundle.main.bundleURL
    @State private var confirm = false
    @State private var reset = false
    @FocusState private var editingDelay: Bool
    @State private var keyboardMonitor: Any?
    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 16) {
                modeSelector
                if engine.running || (engine.trusted && !engine.needsRecovery) {
                    runCard(proxy)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: engine.followsPointer ? 16 : 8) {
                        if engine.needsRecovery {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(engine.t("无法读取点击配置", "Cannot read click settings"), systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(.orange)
                                Text(engine.t("原数据已保留。重置前不会保存修改或执行点击。", "Original data kept. Saving and clicking are disabled until reset."))
                                Button(engine.t("备份并重置…", "Back up and reset…")) { reset = true }
                                    .buttonStyle(ClickButtonStyle(.outline))
                                    .alert(engine.t("备份原数据并保存当前配置？", "Back up original data and save current settings?"), isPresented: $reset) {
                                        Button(engine.t("取消", "Cancel"), role: .cancel) {}
                                        Button(engine.t("备份并重置", "Back up and reset")) { engine.confirmRecovery() }
                                    }
                            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).clickPanel(warning: true)
                        }
                        if !engine.trusted && !engine.running {
                            VStack(alignment: .leading, spacing: 12) { permission }
                                .padding(16).frame(maxWidth: .infinity, alignment: .leading).clickPanel()
                        }
                        if engine.followsPointer {
                            pointer.frame(maxWidth: .infinity, alignment: .leading).padding(16).clickPanel()
                        } else { TargetListView(engine: engine) }
                        VStack(spacing: 8) {
                            Divider()
                            Button { expanded.toggle() } label: {
                                HStack {
                                    Text(engine.t("默认点击参数", "Default click settings"))
                                        .font(.system(size: 14, weight: .semibold))
                                    Spacer()
                                    if !expanded {
                                        Text(engine.plan.defaultDelay.formatted() + " ms · " + cycles)
                                            .font(.system(size: 12)).foregroundStyle(ClickerTheme.muted)
                                    }
                                    Image(systemName: "chevron.down").rotationEffect(.degrees(expanded ? 180 : 0))
                                        .foregroundStyle(ClickerTheme.muted).frame(width: 14)
                                }.frame(minHeight: 36).contentShape(Rectangle())
                            }.buttonStyle(HoverButtonStyle.disclosure)
                                .accessibilityValue(expanded ? engine.t("已展开", "Expanded") : engine.t("已折叠", "Collapsed"))
                            if expanded { timing }
                        }.id("timing")
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: expanded)
                    }.padding(.bottom, 20).padding(.horizontal, 20)
                    .background {
                        GeometryReader { content in
                            Color.clear.preference(key: WorkspaceScrolled.self,
                                value: content.frame(in: .named("workspace")).minY < -0.5)
                        }
                    }
                }
                .coordinateSpace(name: "workspace")
                .overlayPreferenceValue(WorkspaceScrolled.self) { scrolled in
                    if scrolled {
                        LinearGradient(colors: [ClickerTheme.canvas, ClickerTheme.canvas.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 12)
                            .overlay(alignment: .top) {
                                LinearGradient(colors: [.black.opacity(0.10), .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 6)
                            }
                            .padding(.horizontal, 20)
                            .frame(maxHeight: .infinity, alignment: .top)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, -20)
                .onChange(of: engine.selection) { id in
                    if let id, !engine.followsPointer { proxy.scrollTo(id) }
                }
                .onChange(of: expanded) { open in
                    if open { DispatchQueue.main.async { proxy.scrollTo("timing", anchor: .top) } }
                }
            }.padding([.top, .horizontal], 20).frame(maxWidth: 660).frame(maxWidth: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { headerActions }
        }
        .background(ClickerTheme.canvas)
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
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
            if !engine.trusted { Button(engine.t("去开启", "Enable in Settings")) { engine.requestPermission() } }
            Button(engine.t("好", "OK"), role: .cancel) { engine.message = nil }
        } message: { Text(engine.message ?? "") }
    }

    private var modeSelector: some View {
        SlidingSegments(options: [false, true], selection: engine.followsPointer, height: 32, select: { follow in
            guard engine.followsPointer != follow, engine.overlays?.finishEditing() != false else { return }
            engine.followsPointer = follow
        }) { follow in
            Label(follow ? engine.t("跟随鼠标", "Follow pointer") : engine.t("固定位置", "Fixed targets"),
                  systemImage: follow ? "cursorarrow" : "scope")
                .frame(maxWidth: .infinity)
        }
        .accessibilityLabel(engine.t("点击模式", "Click mode"))
        .disabled(engine.running)
    }

    private var headerActions: some View {
        HStack {
            Button(engine.controlsTitle) { engine.setEnabled(!engine.enabled) }
                .buttonStyle(ClickButtonStyle(.outline))
                .help(engine.controlsHelp).accessibilityLabel(engine.controlsHelp)
            Button { engine.overlays?.showSettings() } label: {
                Label(engine.t("应用设置", "Settings"), systemImage: "gearshape").labelStyle(.iconOnly)
            }.buttonStyle(ClickButtonStyle(.ghost)).help(engine.t("应用设置 ⌘,", "Settings ⌘,"))
        }
    }

    private var pointer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(engine.t("限制点击范围", "Limit click area"), isOn: Binding(
                    get: { engine.areaEnabled },
                    set: { enabled in
                        if enabled && engine.pointerArea == nil { engine.pointerOverlay.select(for: engine) }
                        else { engine.areaEnabled = enabled }
                    }
                )).actionCursor()
                Spacer()
                if let area = engine.pointerArea {
                    Text("\(Int(area.rect.width)) × \(Int(area.rect.height))")
                        .foregroundStyle(ClickerTheme.muted)
                    Button(engine.t("清除", "Clear")) { engine.pointerArea = nil }
                        .buttonStyle(ClickButtonStyle(.ghost, height: 28, inset: 6))
                }
                Button(engine.pointerArea == nil ? engine.t("框选范围…", "Select area…") : engine.t("重新框选…", "Reselect…")) {
                    engine.pointerOverlay.select(for: engine)
                }.buttonStyle(ClickButtonStyle(.outline, height: 28, inset: 8))
            }
            HStack(spacing: 20) {
                Toggle(engine.t("点击动画", "Click animation"), isOn: $engine.showPulse).actionCursor()
                Toggle(engine.t("显示范围", "Show outline"), isOn: $engine.showOutline)
                    .actionCursor()
                    .disabled(!engine.areaEnabled)
            }
        }.toggleStyle(ClickCheckboxStyle()).disabled(engine.running)
    }

    @ViewBuilder private var permission: some View {
        Label(engine.t("需要辅助功能权限", "Allow Accessibility"), systemImage: "lock").font(.headline)
        Text(engine.t("用于发送鼠标点击，无需录屏权限。", "Used to send clicks. No screen recording required.")).foregroundStyle(ClickerTheme.muted)
        HStack {
            Button(engine.t("去开启", "Enable in Settings")) { engine.requestPermission() }.buttonStyle(ClickButtonStyle(.primary, height: 36))
            Button(engine.t("重新检测", "Check again")) { engine.refreshPermission(); help = !engine.trusted }.buttonStyle(ClickButtonStyle(.outline, height: 36))
        }
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { help.toggle() }
            } label: {
                HStack {
                    Text(engine.t("已开启仍无法点击？", "Already enabled but still unable to click?"))
                        .fontWeight(.medium)
                    Spacer()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(help ? 180 : 0))
                        .foregroundStyle(ClickerTheme.muted).frame(width: 14)
                }.frame(maxWidth: .infinity, minHeight: 36).contentShape(Rectangle())
            }.buttonStyle(HoverButtonStyle.disclosure)
                .accessibilityValue(help ? engine.t("已展开", "Expanded") : engine.t("已折叠", "Collapsed"))
            if help {
                InstallationHelp(engine: engine, troubleshooting: true, app: installationURL)
            }
        }

    }

    private var cycles: String {
        if let seconds = engine.plan.duration { return engine.t("定时 \(seconds) 秒", "Timer · \(seconds)s") }
        return engine.plan.cycles == 0 ? engine.t("持续循环", "Until stopped") : engine.t("循环 \(engine.plan.cycles) 轮", "\(engine.plan.cycles) cycles")
    }

    private var elapsedLabel: some View {
        Text((engine.finished ? engine.t("用时 ", "Elapsed ") : engine.remaining == nil ? "" : engine.t("剩余 ", "Left ")) + engine.clockText).monospacedDigit()
    }

    private var progressText: Text {
        let count = Text(engine.completedClicks.formatted()).fontWeight(.medium)
        let rounds = Text(engine.completedCycles.formatted()).fontWeight(.medium)
        let actions = Text(engine.t("已执行 ", "")) + count + Text(engine.t(" 次", engine.completedClicks == 1 ? " action" : " actions"))
        if engine.plan.cycles == 0 {
            return actions
        }
        return actions + Text(engine.t(" · 完成 ", " · ")) + rounds + Text(engine.t(" 轮", engine.completedCycles == 1 ? " cycle" : " cycles"))
    }

    private func runCard(_ proxy: ScrollViewProxy) -> some View {
        let missing = engine.followsPointer ? nil : engine.plan.points.first { !$0.disabled && engine.unavailable($0) }
        let keyFailure = engine.stopKeysFailed && engine.hasTargets && missing == nil
        let invalid = !engine.invalidInputs.isEmpty
        let blocked = !engine.running && (invalid || !engine.hasTargets || missing != nil || keyFailure)
        let obstructed = engine.paused && engine.pauseReason == .obstructed
        let title = !engine.hasTargets ? engine.t("没有启用的位置", "No active targets") :
            blocked ? engine.t("暂不可启动", "Cannot start") :
            obstructed ? engine.t("因遮挡暂停", "Target blocked") : engine.statusTitle
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Circle().fill(blocked || engine.paused ? Color.orange : ClickerTheme.green)
                            .frame(width: 8, height: 8)
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                        if engine.running {
                            Text(engine.globalEscapeAvailable ? engine.t("Esc 停止", "Esc to stop") : engine.t("Esc 不可用", "Esc unavailable"))
                                .font(.caption).foregroundStyle(engine.globalEscapeAvailable ? ClickerTheme.muted : Color.orange)
                        }
                    }
                    Group {
                        if invalid {
                            Text(engine.t("默认点击参数有误", "Invalid default click settings"))
                        } else if keyFailure {
                            Text(engine.t("停止快捷键不可用", "Stop shortcuts unavailable"))
                        } else if blocked {
                            if let missing, let index = engine.plan.points.firstIndex(where: { $0.id == missing.id }) {
                                Text(engine.t("请检查位置 \(index + 1) 所在的显示器", "Check display for target \(index + 1)"))
                            } else {
                                Text(engine.t("请至少启用一个位置", "Enable at least one target"))
                            }
                        } else if engine.phase == .ready || engine.countdown > 0 {
                            let summary = engine.followsPointer ? engine.t("左键单击", "Left click") :
                                engine.t("\(engine.activeCount) 个启用位置", engine.activeCount == 1 ? "1 active target" : "\(engine.activeCount) active targets")
                            ViewThatFits(in: .horizontal) {
                                Text(summary + " · " + cycles).fixedSize()
                                Text(summary)
                            }
                        } else {
                            HStack(spacing: 5) {
                                progressText
                                Text("·")
                                if engine.phase == .clicking {
                                    TimelineView(.periodic(from: .now, by: 1)) { _ in elapsedLabel }
                                } else { elapsedLabel }
                            }
                        }
                    }.font(.system(size: 12)).foregroundStyle(ClickerTheme.muted).monospacedDigit()
                }.frame(maxWidth: .infinity, alignment: .leading)
                if blocked {
                    if invalid {
                        Button(engine.t("检查参数", "Review settings")) {
                            expanded = true
                            proxy.scrollTo("timing", anchor: .top)
                        }.buttonStyle(ClickButtonStyle(.outline))
                    } else if keyFailure {
                        Button(engine.t("重新检测", "Check again")) { engine.retryStopKeys() }
                            .buttonStyle(ClickButtonStyle(.outline))
                    } else if let missing {
                        Button(engine.t("查看位置", "Show target")) {
                            engine.selection = missing.id
                            proxy.scrollTo(missing.id, anchor: .center)
                        }
                            .buttonStyle(ClickButtonStyle(.outline))
                    } else if let first = engine.plan.points.first {
                        Button(engine.t("启用位置 1", "Enable target 1")) { engine.togglePoint(first.id) }
                            .buttonStyle(ClickButtonStyle(.outline))
                    }
                } else {
                    Button { engine.toggleRunning(fromButton: true) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: engine.runSymbol).frame(width: 16)
                            Text(engine.runActionTitle).lineLimit(1).minimumScaleFactor(0.85)
                        }.fixedSize(horizontal: true, vertical: false)
                    }.buttonStyle(ClickButtonStyle(.primary, height: 36))
                }
                if !engine.followsPointer && (engine.running || engine.paused) {
                    Button { engine.stop() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "stop.fill").frame(width: 16)
                            Text(engine.stopTitle).fontWeight(.semibold)
                        }.fixedSize(horizontal: true, vertical: false)
                    }.buttonStyle(ClickButtonStyle(.outline, height: 36, inset: 16))
                        .help(engine.stopHelp).accessibilityLabel(engine.stopHelp)
                } else if !blocked {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(engine.runKeyAvailable ? engine.runKey.value : engine.t("快捷键不可用", "Unavailable"))
                        if engine.runKeyAvailable && engine.holdToRun {
                            Text(engine.t("按住运行", "Hold to run"))
                        }
                    }
                        .font(.system(size: 12)).foregroundStyle(ClickerTheme.shortcut)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            Group {
                if let hint = engine.pauseHint {
                    HStack {
                        Text(hint)
                        if obstructed && engine.enabled {
                            Spacer()
                            Button(engine.t("操作栏移至顶部", "Move toolbar to top")) { engine.overlays?.resetPosition() }
                                .buttonStyle(ClickButtonStyle(.outline, height: 28))
                        }
                    }
                }
            }.font(.caption).foregroundStyle(ClickerTheme.muted)
            if engine.paused {
                Text(engine.t("停止或关闭操作栏将清空本次进度。", "Stopping or closing controls resets progress."))
                    .font(.caption).foregroundStyle(ClickerTheme.muted)
            }
        }.padding(16).frame(minHeight: 84).clickPanel(warning: blocked || obstructed)
    }

    private var overwriteMessage: String {
        let count = engine.plan.points.count
        let custom = engine.plan.points.enumerated().compactMap { index, point in
            point.inheritsDefaults ? nil : String(index + 1)
        }.joined(separator: ", ")
        let summary = engine.t("将默认延迟、按住时长和半径应用到 \(count) 个位置。", "Apply default delay, hold and radius to all targets (\(count)).")
        return custom.isEmpty ? summary : summary + engine.t("将覆盖位置 \(custom) 的自定义值。", " Custom values will be replaced for targets \(custom).")
    }

    private var rateSelector: some View {
        let rates = [1, 5, 10, 20, 0]
        let preset = rates.first(where: engine.matchesRate)
        let selected = editingDelay || engine.invalidInputs[.delay] != nil ? 0 : preset ?? 0
        return SlidingSegments(options: rates, selection: selected, height: 28, enabled: { rate in
            rate == 0 || engine.delay(for: rate) != nil
        }, select: { rate in
            engine.commitField?()
            editingDelay = rate == 0
            if let delay = engine.delay(for: rate) {
                engine.invalidInputs[.delay] = nil
                engine.plan.defaultDelay = delay
            }
        }) { rate in
            Text(rate == 0 ? engine.t("自定义", "Custom") : String(rate)).fixedSize().frame(minWidth: rate == 0 ? 50 : 24)
        }
        .accessibilityLabel(engine.t("点击速度", "Click speed"))
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: 12) {
            if engine.paused {
                Label(engine.t("修改点击参数将重置当前进度。", "Changing click settings will reset progress."), systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(engine.t("每秒点击约", "Actions/s ≈"))
                    if engine.plan.isValid && engine.invalidInputs[.delay] == nil && engine.invalidInputs[.hold] == nil {
                        let speed = 1000 / (engine.plan.defaultDelay + engine.plan.defaultHold)
                        Text(speed.formatted(.number.precision(.significantDigits(1...3))) + " / s")
                            .font(.caption).foregroundStyle(ClickerTheme.muted)
                    }
                }
                Spacer()
                rateSelector
            }
            NumberRow(field: .delay, title: engine.t("点击前延迟", "Delay before click"), value: $engine.plan.defaultDelay, unit: "ms", range: ClickPoint.delayRange, workspace: engine)
                .focused($editingDelay)
            NumberRow(field: .hold, title: engine.t("按住时长", "Hold duration"), value: $engine.plan.defaultHold, unit: "ms", range: ClickPoint.holdRange, workspace: engine)
            if !engine.followsPointer {
                NumberRow(field: .radius, title: engine.t("位置随机半径", "Position radius"), value: $engine.plan.defaultRadius,
                          unit: "pt", range: ClickPoint.radiusRange, workspace: engine)
            }
            Divider()
            HStack(spacing: 6) {
                ChoiceMenu(title: engine.t("结束条件", "Stop after"),
                           selection: Binding(get: { engine.plan.stopCondition }, set: engine.setStopCondition),
                           choices: [(.continuous, engine.t("持续循环", "Until stopped")),
                                     (.cycles, engine.t("指定轮数", "Cycles")),
                                     (.duration, engine.t("指定时长", "Duration"))])
                if engine.plan.duration != nil {
                    ValidatedNumber(engine: engine, field: .duration, title: engine.t("时长", "Duration"),
                                    value: Binding(get: { engine.plan.duration ?? 300 }, set: { engine.plan.duration = $0 }),
                                    range: ClickPlan.durationRange, format: IntegerFormatStyle<Int>.number.grouping(.never))
                    Text(engine.t("秒", "sec")).font(.system(size: 12)).foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
                } else if engine.plan.cycles != 0 {
                    ValidatedNumber(engine: engine, field: .cycles, title: engine.t("轮数", "Cycles"), value: $engine.plan.cycles,
                                    range: ClickPlan.fixedCyclesRange, format: IntegerFormatStyle<Int>.number.grouping(.never))
                    Text(engine.t("轮", "×")).font(.system(size: 12)).foregroundStyle(ClickerTheme.muted).frame(width: 24, alignment: .leading)
                }
            }
            if engine.plan.duration != nil {
                HStack {
                    Text(engine.t("常用时长", "Presets"))
                    Spacer()
                    ForEach([1, 5, 10], id: \.self) { minutes in
                        Button(engine.t("\(minutes) 分钟", "\(minutes) min")) {
                            engine.commitField?()
                            engine.invalidInputs[.duration] = nil
                            engine.plan.duration = minutes * 60
                        }.buttonStyle(ClickButtonStyle(.outline, height: 28))
                    }
                }
            }
            if !engine.followsPointer && engine.plan.points.contains(where: { !$0.inheritsDefaults }) {
                HStack {
                    Text(engine.t("自定义位置保持独立", "Custom targets stay independent"))
                        .font(.system(size: 12)).foregroundStyle(ClickerTheme.muted)
                    Spacer()
                    Button(engine.t("应用到所有位置…", "Apply to all…")) { confirm = true }
                        .buttonStyle(ClickButtonStyle(.link)).disabled(!engine.plan.isValid || !engine.invalidInputs.isEmpty)
                        .alert(engine.t("覆盖所有位置的参数？", "Overwrite all target settings?"), isPresented: $confirm) {
                            Button(engine.t("取消", "Cancel"), role: .cancel) {}
                            Button(engine.t("应用到全部", "Apply to all")) { engine.applyDefaults() }
                        } message: { Text(overwriteMessage) }
                }.frame(minHeight: 28)
            }
        }.font(.body).padding(16).clickPanel()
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
