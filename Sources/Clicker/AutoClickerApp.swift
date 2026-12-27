import AppKit
import Carbon
import SwiftUI

@main
struct AutoClickerApp: App {
    private let initialSize = MainView.initialSize(followsPointer: UserDefaults.standard.bool(forKey: "follow"))
    @StateObject private var engine = ClickEngine()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window(engine.appName, id: "main") {
            MainView(engine: engine)
                .onAppear { delegate.configure(engine) }
                .onExitCommand { if engine.running { engine.stop() } }
                .onDeleteCommand {
                    guard !engine.followsPointer, !(NSApp.keyWindow?.firstResponder is NSTextView) else { return }
                    engine.deletePoint()
                }
        }
        .defaultSize(width: initialSize.width, height: initialSize.height)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .undoRedo) {
                Button(engine.t("撤销删除位置", "Undo Delete Target")) { engine.undoDelete() }
                    .disabled(!engine.canUndoDelete)
            }
            CommandGroup(replacing: .appSettings) {
                Button(engine.t("设置…", "Settings…")) {
                    engine.overlays?.showSettings()
                }.keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu(engine.t("点击控制", "Click Controls")) {
                Button(engine.controlsTitle) { engine.setEnabled(!engine.enabled) }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                Button(engine.runActionTitle) { engine.toggleRunning(fromButton: true) }.disabled(!engine.canToggleRun)
                if !engine.followsPointer { Button(engine.stopTitle) { engine.stop() }.disabled(!engine.running && !engine.paused) }
                Divider()
                Button(engine.t("新增点击位置", "Add target")) { engine.addPoint() }.disabled(!engine.canAddPoint)
                if !engine.followsPointer { Button(engine.targetsVisible ? engine.t("隐藏点击位置", "Hide targets") : engine.t("显示点击位置", "Show targets")) { engine.overlays?.toggleVisibility() } }
            }
        }
        Window(engine.t("应用设置", "Settings"), id: "preferences") {
            PreferencesView(engine: engine)
        }.defaultSize(width: 500, height: 600)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var engine: ClickEngine?
    private var escapeHotkey: EventHotKeyRef?
    private var captureHotkey: EventHotKeyRef?
    private var hotkey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var statusItem: NSStatusItem?

    func configure(_ engine: ClickEngine) {
        guard self.engine == nil else { return }
        self.engine = engine
        engine.overlays = OverlayController(engine: engine)
        engine.applyAppearance()
        NSApp.windows.first(where: { $0.isVisible && !($0 is NSPanel) })?.identifier = NSUserInterfaceItemIdentifier("main")
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue()
            var hotkeyID = EventHotKeyID(signature: 0, id: 0)
            guard let event = event else { return OSStatus(eventNotHandledErr) }
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID) == noErr else { return OSStatus(eventNotHandledErr) }
            guard hotkeyID.signature == 0x4155434C else { return OSStatus(eventNotHandledErr) }
            let identifier = hotkeyID.id
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated {
                guard let engine = delegate.engine else { return }
                if let receive = engine.receiveShortcut {
                    if pressed && (identifier == 1 || identifier == 3) {
                        receive(identifier == 1 ? engine.runKey : engine.captureKey)
                    }
                    if identifier == 1 && !pressed { engine.handleRunKey(pressed: false) }
                    return
                }
                switch identifier {
                case 1: engine.handleRunKey(pressed: pressed)
                case 2 where pressed: engine.stop()
                case 3 where pressed: engine.addPoint(at: NSEvent.mouseLocation)
                default: break
                }
            }
            return noErr
        }, 2, &types, Unmanaged.passUnretained(self).toOpaque(), &handler)
        engine.registerKey = { [weak self] key, capture in
            guard installed == noErr, let self else { return false }
            return self.register(key, capture: capture)
        }
        engine.runKeyAvailable = engine.registerKey?(engine.runKey, false) == true
        engine.captureKeyAvailable = engine.registerKey?(engine.captureKey, true) == true
        if !engine.runKeyAvailable || !engine.captureKeyAvailable {
            engine.message = engine.t("全局快捷键被占用，请通过操作栏或菜单栏停止。", "The global shortcut is unavailable. Use the floating toolbar or menu bar to stop.")
        }
        engine.setEscapeEnabled = { [weak self] running in self?.updateEscapeHotkey(running) }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let transform = NSAffineTransform()
            transform.scale(by: 18 / 660)
            transform.translateX(by: -170, yBy: -190)
            transform.concat()
            let green = NSColor.black
            for radius: CGFloat in [253, 142] {
                let ring = NSBezierPath()
                ring.appendArc(withCenter: CGPoint(x: 500, y: 545), radius: radius, startAngle: -4, endAngle: 244, clockwise: false)
                green.setStroke()
                ring.lineWidth = 60
                ring.lineCapStyle = .round
                ring.stroke()
            }

            let cursor = NSBezierPath()
            cursor.move(to: CGPoint(x: 493, y: 553))
            cursor.line(to: CGPoint(x: 501, y: 317))
            cursor.line(to: CGPoint(x: 560, y: 376))
            cursor.line(to: CGPoint(x: 618, y: 248))
            cursor.line(to: CGPoint(x: 683, y: 278))
            cursor.line(to: CGPoint(x: 625, y: 405))
            cursor.line(to: CGPoint(x: 716, y: 410))
            cursor.close()
            green.setFill()
            cursor.fill()
            cursor.lineWidth = 14
            cursor.lineJoinStyle = .round
            green.setStroke()
            cursor.stroke()
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = engine.appName
        item.button?.image = icon
        item.button?.target = self
        item.button?.action = #selector(openStatusMenu)
        statusItem = item
    }

    private func register(_ key: Shortcut, capture: Bool) -> Bool {
        guard let keyCode = key.keyCode else { return false }
        var flags = 0
        if key.modifier.contains("⌃") { flags |= controlKey }
        if key.modifier.contains("⌥") { flags |= optionKey }
        if key.modifier.contains("⇧") { flags |= shiftKey }
        if key.modifier.contains("⌘") { flags |= cmdKey }
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x4155434C, id: capture ? 3 : 1)
        let code = UInt32(keyCode)
        guard RegisterEventHotKey(code, UInt32(flags), id, GetApplicationEventTarget(), 0, &ref) == noErr else { return false }
        if let old = capture ? captureHotkey : hotkey { UnregisterEventHotKey(old) }
        if capture { captureHotkey = ref } else { hotkey = ref }
        return true
    }

    @objc private func openStatusMenu() {
        guard let engine, let item = statusItem else { return }
        let menu = NSMenu()
        let toggle = NSMenuItem(title: engine.runActionTitle, action: #selector(toggleRun), keyEquivalent: "")
        menu.autoenablesItems = false
        toggle.isEnabled = engine.canToggleRun
        toggle.target = self
        menu.addItem(toggle)
        if !engine.followsPointer && (engine.running || engine.paused) {
            let stop = NSMenuItem(title: engine.stopTitle, action: #selector(stopRun), keyEquivalent: "")
            stop.target = self
            menu.addItem(stop)
        }
        let settings = NSMenuItem(title: engine.t("打开自动点击器", "Open Auto Clicker"), action: #selector(openApp), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: engine.t("退出", "Quit"), action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }
    private func updateEscapeHotkey(_ running: Bool) {
        if let escapeHotkey { UnregisterEventHotKey(escapeHotkey); self.escapeHotkey = nil }
        engine?.globalEscapeAvailable = false
        guard running else { return }
        let result = RegisterEventHotKey(UInt32(kVK_Escape), 0, EventHotKeyID(signature: 0x4155434C, id: 2), GetApplicationEventTarget(), 0, &escapeHotkey)
        engine?.globalEscapeAvailable = result == noErr
    }

    @objc private func stopRun() { engine?.stop() }
    @objc private func toggleRun() { engine?.toggleRunning(fromButton: true) }
    @objc private func openApp() { engine?.overlays?.showMain() }
    @objc private func quitApp() { NSApp.terminate(nil) }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { engine?.overlays?.showMain() }
        return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        engine?.overlays?.finishEditing() == false ? .terminateCancel : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.stop()
        engine?.save()
        if let hotkey { UnregisterEventHotKey(hotkey) }
        if let captureHotkey { UnregisterEventHotKey(captureHotkey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
