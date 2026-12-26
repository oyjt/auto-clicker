import AppKit
import SwiftUI
import ClickerCore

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
            Section(engine.t("运行保护", "Run safeguards")) {
                Picker(engine.t("按钮启动倒计时", "Button countdown"), selection: $engine.startDelay) {
                    Text(engine.t("默认（仅跟随鼠标 3 秒）", "Default (3s for pointer only)")).tag(-1)
                    Text(engine.t("关闭", "Off")).tag(0)
                    ForEach([1, 3, 5], id: \.self) { seconds in Text("\(seconds) s").tag(seconds) }
                }
                Toggle(engine.t("固定位置运行时，移动鼠标暂停", "Pause fixed targets on pointer movement"), isOn: $engine.pauseOnMove)
            }.disabled(engine.running)
            Section(engine.t("权限", "Permissions")) {
                HStack {
                    Label(engine.t("辅助功能", "Accessibility"), systemImage: "hand.raised")
                    Spacer()
                    Label(engine.trusted ? engine.t("已授权", "Allowed") : engine.t("未授权", "Not allowed"), systemImage: engine.trusted ? "checkmark.circle.fill" : "exclamationmark.circle").foregroundStyle(engine.trusted ? ClickerTheme.accent : .secondary)
                    Button(engine.t("系统设置", "System Settings")) { engine.requestPermission() }
                }
                InstallationHelp(engine: engine)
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
            .background(PermissionWindow(engine: engine))
            .onDisappear { stopRecording() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                if capture != nil { error = nil; stopRecording() }
            }
    }
}

struct InstallationHelp: View {
    let engine: ClickEngine
    private let app = Bundle.main.bundleURL
    @State private var copies: [URL] = []
    @State private var showInstallHint = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if showInstallHint {
                Text(engine.t("请先将应用复制到「应用程序」，再从那里启动并授权。", "Copy to Applications, then launch and authorize that copy.")).foregroundStyle(.orange)
            }
            if !copies.isEmpty {
                Text(engine.t("发现其他副本，请确认授权的是当前应用。", "Other copies found. Grant access to the running app.")).foregroundStyle(.orange)
                ForEach(copies, id: \.self) { url in Text(url.path).textSelection(.enabled) }
            }
            Button(engine.t("在访达中显示当前副本", "Reveal running app in Finder")) {
                NSWorkspace.shared.activateFileViewerSelecting([app])
            }
        }.font(.caption)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }

    private func refresh() {
        let readOnly = try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly
        showInstallHint = app.path.contains("/AppTranslocation/") || (app.path.hasPrefix("/Volumes/") && readOnly == true)
        guard let id = Bundle.main.bundleIdentifier else { return }
        copies = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: id).filter {
            $0.resolvingSymlinksInPath().path != app.resolvingSymlinksInPath().path && FileManager.default.fileExists(atPath: $0.path)
        }
    }
}
