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
    @FocusState private var editingDelay: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                Picker(engine.t("点击模式", "Click mode"), selection: $engine.followsPointer) {
                    Text(engine.t("固定位置", "Fixed targets")).tag(false)
                    Text(engine.t("跟随鼠标", "Follow pointer")).tag(true)
                }.pickerStyle(.segmented).labelsHidden().disabled(engine.running)
                VStack(alignment: .leading, spacing: 14) {
                    if engine.trusted || engine.running { runCard } else { permission }
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                if engine.followsPointer {
                    pointer
                } else { targets }
                Divider()
                DisclosureGroup(engine.t("默认点击参数", "Default click settings"), isExpanded: $expanded) {
                    timing.padding(.top, 10)
                }.font(.headline)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: expanded)
            }.padding(22).frame(maxWidth: 660).frame(maxWidth: .infinity)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: engine.followsPointer)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: engine.plan.points.count)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: 470, minHeight: 440)
        .tint(ClickerTheme.accent)
        .onAppear {
            engine.applyAppearance()
            engine.openMain = { openWindow(id: "main") }
            engine.openSettings = { openWindow(id: "preferences") }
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
            Text(engine.t("点击播放按钮后有 3 秒时间移动鼠标。固定位置已保留。", "Play gives you 3 seconds to move the pointer. Fixed targets are saved."))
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
            Text(engine.t("更新后可能仍保留旧授权。退出应用，移除旧条目，再添加当前副本：", "After updating, quit the app, remove the old entry and add this copy:") + "\n" + Bundle.main.bundlePath)
                .font(.caption).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cycles: String {
        engine.plan.cycles == 0 ? engine.t("持续循环", "Until stopped") : engine.t("循环 \(engine.plan.cycles) 轮", "\(engine.plan.cycles) cycles")
    }

    private var elapsedLabel: some View {
        let seconds = engine.elapsed
        return Text(String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)).monospacedDigit()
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
        if engine.plan.cycles == 0 && (engine.followsPointer || (engine.plan.points.count == 1 && engine.plan.points.first?.repetitions == 1)) {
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
            } else {
                Text((engine.followsPointer ? engine.t("左键单击", "Left click") : engine.t("\(engine.plan.points.count) 个位置", engine.plan.points.count == 1 ? "1 target" : "\(engine.plan.points.count) targets")) + " · " + cycles)
            }
        }.foregroundStyle(.secondary).monospacedDigit()
        HStack(spacing: 10) {
            Button { engine.toggleRunning(fromButton: true) } label: {
                Label(engine.runActionTitle, systemImage: engine.runSymbol)
                    .id(engine.runSymbol).transition(.opacity)
            }.buttonStyle(RunButtonStyle(primary: true))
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
                else if engine.holdToRun { Text(engine.t("按住运行", "Hold to run")).font(.caption) }
            }.foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var targets: some View {
        HStack {
            Text(engine.t("点击位置", "Targets")).font(.headline)
            Spacer()
            Button { engine.addPoint() } label: { Label(engine.t("添加位置", "Add target"), systemImage: "plus") }
                .disabled(!engine.canAddPoint)
        }
        VStack(spacing: 0) {
            ForEach(Array(engine.plan.points.enumerated()), id: \.element.id) { index, point in
                if index > 0 { Divider().padding(.leading, 64) }
                targetRow(point, number: index + 1)
            }
        }.background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        Text((engine.captureKeyAvailable ? engine.captureKey.value + engine.t(" 在指针处添加", " to add at pointer") : engine.t("取点快捷键不可用", "Capture shortcut unavailable")) + engine.t(" · 拖动标记定位，双击标记或列表行编辑", " · Drag to move · Double-click a marker or row to edit"))
            .font(.caption).foregroundStyle(.secondary)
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
        HStack(spacing: 14) {
            HStack(spacing: 14) {
                Text("\(number)").font(.system(size: 15, weight: .medium, design: .rounded))
                    .frame(width: 32, height: 32)
                    .foregroundStyle(ClickerTheme.accent)
                    .background(ClickerTheme.green.opacity(engine.running ? 0.20 : 0.09), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    Text(engine.kindName(point.kind)).font(.system(size: 13, weight: .medium))
                    Text(targetSummary(point))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Text(verbatim: "\(Int(point.x)), \(Int(point.y))").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).monospacedDigit()
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { engine.overlays?.edit(point.id) }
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
        .background(ClickerTheme.green.opacity(engine.highlightedPoint == point.id ? 0.10 : 0), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
        .onHover { engine.highlight(point.id, active: $0) }
        .onDisappear { engine.highlight(point.id, active: false) }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: engine.highlightedPoint == point.id)
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: 12) {
            if engine.paused {
                Label(engine.t("修改点击参数将重置当前进度。", "Changing click settings will reset progress."), systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text(engine.t("新位置和跟随鼠标使用默认值。无效输入会恢复原值。", "Defaults apply to new targets and pointer mode. Invalid entries revert.")).font(.caption).foregroundStyle(.secondary)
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
                Picker(engine.t("循环", "Repeat"), selection: Binding(get: { engine.plan.cycles != 0 }, set: { engine.commitField?(); engine.setFixedCycles($0) })) {
                    Text(engine.t("持续循环", "Until stopped")).tag(false)
                    Text(engine.t("指定轮数", "Fixed cycles")).tag(true)
                }
                if engine.plan.cycles != 0 {
                    ValidatedNumber(engine: engine, title: engine.t("轮数", "Cycles"), value: $engine.plan.cycles,
                                    range: ClickPlan.fixedCyclesRange, format: IntegerFormatStyle<Int>.number.grouping(.never))
                        .frame(width: 86)
                }
            }
            if !engine.followsPointer {
                Button(engine.t("应用到现有 \(engine.plan.points.count) 个位置…", "Apply to existing targets (\(engine.plan.points.count))…")) { confirm = true }
                    .disabled(!engine.plan.isValid)
                    .alert(engine.t("覆盖所有位置的延迟、按住时长和随机半径？", "Replace delay, hold duration and radius for all targets?"), isPresented: $confirm) {
                        Button(engine.t("取消", "Cancel"), role: .cancel) {}
                        Button(engine.t("应用", "Apply"), role: .destructive) { engine.applyDefaults() }
                    }
            }
        }.font(.body).padding(16).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            .disabled(engine.running)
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

struct PreferencesView: View {
    @ObservedObject var engine: ClickEngine
    var version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    @State private var capture: Bool?
    @State private var monitor: Any?
    @State private var error: String?

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        capture = nil
        engine.receiveShortcut = nil
    }

    private func record(_ target: Bool) {
        stopRecording()
        error = nil
        capture = target
        engine.receiveShortcut = { key in
            stopRecording()
            update(key, target)
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { error = nil; stopRecording(); return nil }
            guard let key = Shortcut.recorded(code: Int(event.keyCode), flags: event.modifierFlags) else {
                error = engine.t("请使用支持的组合键，如 ⌃⌥A。Esc 取消。", "Try a supported combination such as ⌃⌥A. Esc cancels.")
                return nil
            }
            engine.receiveShortcut?(key)
            return nil
        }
    }

    private func update(_ key: Shortcut, _ target: Bool) {
        error = nil
        if key == (target ? engine.runKey : engine.captureKey) {
            error = engine.t("这个组合已用于另一项操作，请换一个快捷键。", "That shortcut is assigned to the other action. Choose a different one.")
        } else if !engine.changeKey(key, capture: target, report: false) {
            error = engine.t("快捷键不可用，已保留原组合。", "Shortcut unavailable. Previous shortcut kept.")
        }
    }

    private func shortcutRow(_ title: String, capture target: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            if !(target ? engine.captureKeyAvailable : engine.runKeyAvailable) {
                Button(engine.t("重试注册", "Retry registration")) {
                    stopRecording()
                    update(target ? engine.captureKey : engine.runKey, target)
                }.foregroundStyle(.orange)
            }
            Button(capture == target ? engine.t("请按下快捷键…", "Press shortcut…") : (target ? engine.captureKey : engine.runKey).value) {
                if capture == target { error = nil; stopRecording() } else { record(target) }
            }.accessibilityLabel(title)
            Button { stopRecording(); update(target ? .capture : .run, target) } label: {
                Label(engine.t("恢复默认", "Restore default"), systemImage: "arrow.counterclockwise").labelStyle(.iconOnly)
            }.help(engine.t("恢复默认", "Restore default"))
        }.disabled(engine.running)
    }

    var body: some View {
        Form {
            Section(engine.t("通用", "General")) {
                Picker(engine.t("外观", "Appearance"), selection: $engine.appearance) {
                    Text(engine.t("跟随系统", "System")).tag(AppearanceMode.system)
                    Text(engine.t("浅色", "Light")).tag(AppearanceMode.light)
                    Text(engine.t("深色", "Dark")).tag(AppearanceMode.dark)
                }.pickerStyle(.segmented)
                Picker(engine.t("语言", "Language"), selection: $engine.language) {
                    Text(engine.t("跟随系统", "System default")).tag(AppLanguage.system)
                    Text("简体中文").tag(AppLanguage.zh)
                    Text("English").tag(AppLanguage.en)
                }
            }
            Section(engine.t("快捷键", "Shortcuts")) {
                shortcutRow(engine.t("开始 / 暂停", "Start / pause"), capture: false)
                shortcutRow(engine.t("在指针处添加位置", "Add at pointer"), capture: true)
                if let error { Text(error).foregroundStyle(.orange) }
                if capture != nil { Text(Shortcut.modifiers.joined(separator: "   ") + "   ·   Esc " + engine.t("取消", "Cancel")).font(.caption) }
                Toggle(engine.t("按住快捷键运行，松开暂停", "Hold shortcut to run, release to pause"), isOn: $engine.holdToRun).disabled(engine.running)
                LabeledContent(engine.t("停止当前执行", "Stop current run"), value: engine.running && !engine.globalEscapeAvailable
                    ? engine.t("Esc 不可用", "Esc unavailable") : engine.t("运行时按 Esc", "Esc while running"))
            }
            Section(engine.t("权限", "Permissions")) {
                HStack {
                    Label(engine.t("辅助功能", "Accessibility"), systemImage: "hand.raised")
                    Spacer()
                    Label(engine.trusted ? engine.t("已授权", "Allowed") : engine.t("未授权", "Not allowed"), systemImage: engine.trusted ? "checkmark.circle.fill" : "exclamationmark.circle").foregroundStyle(engine.trusted ? ClickerTheme.accent : .secondary)
                    Button(engine.t("系统设置", "System Settings")) { engine.requestPermission() }
                }
            }
            Section(engine.t("关于", "About")) {
                HStack {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 32, height: 32)
                    Text(engine.appName)
                    Spacer()
                    Text(version).foregroundStyle(.secondary)
                }
                Link(destination: URL(string: "https://github.com/oyjt/auto-clicker/releases")!) {
                    HStack(spacing: 4) {
                        Text(engine.t("在 GitHub 查看版本", "Releases on GitHub"))
                        Image(systemName: "arrow.up.right").font(.caption)
                    }
                }
            }
        }.formStyle(.grouped).tint(ClickerTheme.accent).frame(minWidth: 460, minHeight: 440)
            .onDisappear { stopRecording() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                if capture != nil { error = nil; stopRecording() }
            }
    }
}

private struct ValidatedNumber<Value: Comparable, Format: ParseableFormatStyle>: View where Format.FormatInput == Value, Format.FormatOutput == String {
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
