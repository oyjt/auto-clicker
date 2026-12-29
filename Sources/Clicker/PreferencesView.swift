import AppKit
import SwiftUI
import ClickerCore

struct PreferencesView: View {
    @ObservedObject var engine: ClickEngine
    @ObservedObject var updates: UpdateCheck
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var updateStatus: AppRelease.Status { updates.status }
    @State private var hoveringReleases = false
    @State private var capture: Bool?
    @State private var monitor: Any?
    @State private var error: String?


    private var releases: URL {
        if case .available(let latest) = updateStatus {
            return AppRelease.releases.appending(path: "tag/v\(latest)")
        }
        return AppRelease.releases
    }

    private var updateMessage: String? {
        switch updateStatus {
        case .current: return engine.t("已是最新版本", "Up to date")
        case .preparing: return engine.t("新版安装包正在准备中，请稍后再试。", "New release pending. Try again later.")
        case .failed: return engine.t("检查失败，请稍后重试或前往 GitHub 查看。", "Check failed. Try again later or visit GitHub.")
        case .available(let version): return engine.t("发现新版本 v\(version)", "New version available: v\(version)")
        case .idle, .checking: return nil
        }
    }

    @ViewBuilder private var updateButton: some View {
        if case .available(let latest) = updateStatus, let url = updateStatus.downloadURL {
            Link(destination: url) {
                Label(engine.t("下载 v\(latest)", "Download v\(latest)"), systemImage: "arrow.down.to.line")
            }.buttonStyle(ClickButtonStyle(.primary, height: 32))
        } else {
            let checking = updateStatus == .checking
            Button {
                Task { await updates.check(manual: true) }
            } label: {
                Label {
                    Text(checking ? engine.t("检查中…", "Checking…") : engine.t("检查更新", "Check for Updates"))
                } icon: {
                    let icon = Image(systemName: "arrow.2.circlepath").rotationEffect(.degrees(-45))
                    if updateStatus.spinsIcon(reduceMotion: reduceMotion) {
                        TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
                            let phase = max(0, frame.date.timeIntervalSince(updates.startedAt)).truncatingRemainder(dividingBy: 1)
                            icon.rotationEffect(.degrees(360 * phase))
                        }
                    } else {
                        icon
                    }
                }
            }.buttonStyle(ClickButtonStyle(.outline, height: 32)).disabled(checking)
        }
    }

    private var about: some View {
        section(engine.t("关于", "About")) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(engine.appName).font(.system(size: 15, weight: .semibold))
                    Text(engine.t("版本 v\(updates.version)", "Version v\(updates.version)")).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                updateButton
            }.padding(.vertical, 14)
            if let updateMessage {
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack { Text(updateMessage); Spacer(); notesLink }
                    VStack(alignment: .leading, spacing: 8) { Text(updateMessage); notesLink }
                }.padding(.vertical, 14)
            }
        }
    }

    @ViewBuilder private var notesLink: some View {
        if updateStatus != .current {
            Link(destination: releases) {
                HStack(spacing: 4) {
                    Text(updateStatus.downloadURL == nil ? engine.t("在 GitHub 查看版本", "Releases on GitHub") : engine.t("查看更新说明", "Release Notes"))
                        .underline(hoveringReleases)
                    Image(systemName: "arrow.up.right").font(.caption)
                }.foregroundStyle(ClickerTheme.accent).contentShape(Rectangle())
            }.actionCursor().onHover { hoveringReleases = $0 }.help(releases.absoluteString)
        }
    }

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
                }.buttonStyle(HoverButtonStyle(iconColor: .orange))
            }
            Button(capture == target ? engine.t("请按下快捷键…", "Press shortcut…") : (target ? engine.captureKey : engine.runKey).value) {
                if capture == target { error = nil; stopRecording() } else { record(target) }
            }.buttonStyle(ClickButtonStyle(.outline)).accessibilityLabel(title)
            Button { stopRecording(); update(target ? .capture : .run, target) } label: {
                Label(engine.t("恢复默认", "Restore default"), systemImage: "arrow.counterclockwise").labelStyle(.iconOnly)
            }.buttonStyle(ClickButtonStyle(.ghost)).help(engine.t("恢复默认", "Restore default"))
        }.disabled(engine.running)
    }

    private func appearanceButton(_ mode: AppearanceMode, _ title: String) -> some View {
        let selected = engine.appearance == mode
        return Button { engine.appearance = mode } label: {
            Text(title).frame(minWidth: 52)
        }.buttonStyle(ClickButtonStyle(selected ? .segment : .ghost, height: 28))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 14, weight: .semibold))
            VStack(alignment: .leading, spacing: 0) {
                content()
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).clickPanel()
        }
    }

    var body: some View {
        GeometryReader { viewport in
            settings(viewport: viewport.size)
        }.background(ClickerTheme.canvas).tint(ClickerTheme.accent).frame(minWidth: 460, minHeight: 440)
            .background(PermissionWindow(engine: engine))
            .onDisappear { stopRecording() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                if capture != nil { error = nil; stopRecording() }
            }
    }

    private func settings(viewport: CGSize) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section(engine.t("通用", "General")) {
                    HStack {
                        Text(engine.t("外观", "Appearance"))
                        Spacer()
                        HStack(spacing: 2) {
                            appearanceButton(.system, engine.t("跟随系统", "System"))
                            appearanceButton(.light, engine.t("浅色", "Light"))
                            appearanceButton(.dark, engine.t("深色", "Dark"))
                        }.padding(2).background(ClickerTheme.subtle, in: ClickerTheme.control)
                    }.frame(minHeight: 46)
                    Divider()
                    ChoiceMenu(title: engine.t("语言", "Language"), selection: $engine.language,
                               choices: [(.system, engine.t("跟随系统", "System default")), (.zh, "简体中文"), (.en, "English")]).frame(minHeight: 46)
                }
                section(engine.t("快捷键", "Shortcuts")) {
                    shortcutRow(engine.followsPointer ? engine.t("开始 / 取消", "Start / cancel") : engine.t("开始 / 暂停", "Start / pause"), capture: false).frame(minHeight: 46)
                    Divider()
                    shortcutRow(engine.t("在指针处添加位置", "Add at pointer"), capture: true).frame(minHeight: 46)
                    Divider()
                    if let error { Text(error).foregroundStyle(ClickerTheme.warning).padding(.vertical, 6) }
                    if capture != nil { Text(Shortcut.modifiers.joined(separator: "   ") + "   ·   Esc " + engine.t("取消", "Cancel")).font(.caption) }
                    SwitchRow(title: engine.followsPointer ? engine.t("按住快捷键运行，松开取消", "Hold shortcut to run, release to cancel") : engine.t("按住快捷键运行，松开暂停", "Hold shortcut to run, release to pause"), value: $engine.holdToRun)
                        .help(engine.t("只影响快捷键，操作栏按钮仍可单击切换。", "Only affects the shortcut. Toolbar buttons still toggle with a click."))
                        .disabled(engine.running).frame(minHeight: 46)
                    Divider()
                    HStack {
                        Text(engine.stopTitle)
                        Spacer()
                        Text(engine.running && !engine.globalEscapeAvailable
                            ? engine.t("Esc 不可用", "Esc unavailable") : engine.t("运行时按 Esc", "Esc while running")).foregroundStyle(ClickerTheme.muted)
                    }.frame(minHeight: 46)
                }
                section(engine.t("运行保护", "Run safeguards")) {
                    ChoiceMenu(title: engine.t("按钮启动倒计时", "Button countdown"), selection: $engine.startDelay,
                               choices: [(-1, engine.t("默认（仅跟随鼠标 3 秒）", "Default (pointer only, 3s)")),
                                         (0, engine.t("关闭", "Off")), (1, "1 s"), (3, "3 s"), (5, "5 s")]).frame(minHeight: 46)
                    Divider()
                    SwitchRow(title: engine.t("固定位置运行时，移动鼠标暂停", "Pause fixed targets on pointer movement"), value: $engine.pauseOnMove)
                        .help(engine.t("手动移动鼠标时暂停，保留当前进度。跟随鼠标模式不受影响。", "Moving the mouse pauses fixed targets and keeps progress. Follow pointer is unaffected."))
                        .frame(minHeight: 46)
                }.disabled(engine.running)
                section(engine.t("权限", "Permissions")) {
                    HStack {
                        Label(engine.t("辅助功能", "Accessibility"), systemImage: "hand.raised")
                        Spacer()
                        Label(engine.trusted ? engine.t("已授权", "Allowed") : engine.t("未授权", "Not allowed"), systemImage: engine.trusted ? "checkmark.circle.fill" : "exclamationmark.circle").foregroundStyle(engine.trusted ? ClickerTheme.accent : .secondary)
                        Button(engine.t("系统设置", "System Settings")) { engine.requestPermission() }.buttonStyle(ClickButtonStyle(.outline, height: 28))
                    }.frame(minHeight: 46)
                    Divider()
                    InstallationHelp(engine: engine).padding(.vertical, 10)
                }
                about.background {
                    GeometryReader { frame in
                        let visible = frame.frame(in: .named("settings")).intersects(CGRect(origin: .zero, size: viewport))
                        Color.clear.task(id: visible) {
                            if visible && AppRelease.current != nil {
                                Task { await updates.check(manual: false) }
                            }
                        }
                    }
                }
            }.padding(20)
        }.coordinateSpace(name: "settings")
    }
}

struct InstallationHelp: View {
    let engine: ClickEngine
    var troubleshooting = false
    var app = Bundle.main.bundleURL
    @State private var copies: [URL] = []
    @State private var showInstallHint = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCopies = false

    private func path(_ url: URL) -> some View {
        Text(verbatim: url.path)
            .font(.system(size: 12, design: .monospaced))
            .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showInstallHint {
                Text(engine.t("请先将应用复制到「应用程序」，再从那里启动并授权。", "Copy to Applications, then launch and authorize that copy."))
                    .foregroundStyle(ClickerTheme.warning)
            }
            if troubleshooting {
                Text(engine.t("更新后可能仍保留旧授权。请退出应用，在辅助功能设置中移除旧条目，再添加下方的当前副本。", "An update can leave an old permission entry. Quit the app, remove the old entry in Accessibility settings, then add the copy shown below."))
                    .foregroundStyle(ClickerTheme.muted).fixedSize(horizontal: false, vertical: true)
            }
            if troubleshooting || !copies.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(engine.t("当前运行的副本", "Running copy")).fontWeight(.medium)
                    path(app)
                }.padding(12).background(ClickerTheme.subtle, in: ClickerTheme.control)
            }
            Button(engine.t("在访达中显示当前副本", "Reveal running app in Finder")) {
                NSWorkspace.shared.activateFileViewerSelecting([app])
            }.buttonStyle(ClickButtonStyle(.outline))
            if !copies.isEmpty {
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showCopies.toggle() }
                } label: {
                    HStack {
                        Image(systemName: "exclamationmark.triangle")
                        Text(engine.t("另有 \(copies.count) 个副本，请核对授权对象", "Other copies (\(copies.count)) · Check which copy has access"))
                        Spacer()
                        Image(systemName: "chevron.down").rotationEffect(.degrees(showCopies ? 180 : 0)).frame(width: 14)
                    }.foregroundStyle(ClickerTheme.warning)
                        .frame(maxWidth: .infinity, minHeight: 36).contentShape(Rectangle())
                }.buttonStyle(HoverButtonStyle.disclosure)
                    .accessibilityValue(showCopies ? engine.t("已展开", "Expanded") : engine.t("已折叠", "Collapsed"))
                if showCopies {
                    ForEach(copies, id: \.self) { url in path(url).foregroundStyle(ClickerTheme.muted) }
                }
            }
        }.font(.system(size: 12)).frame(maxWidth: .infinity, alignment: .leading)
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
