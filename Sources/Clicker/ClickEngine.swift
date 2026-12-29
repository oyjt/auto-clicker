import AppKit
import ApplicationServices
import ClickerCore
import SwiftUI

@MainActor
final class ClickEngine: ObservableObject {
    @Published var appearance = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "system") ?? .system {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: "appearance"); applyAppearance() }
    }
    @Published var language = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "system") ?? .system {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language"); overlays?.refresh() }
    }
    enum Input { case delay, hold, radius, duration, cycles }
    @Published var invalidInputs: [Input: String] = [:]
    var canToggleRun: Bool { running || (hasTargets && invalidInputs.isEmpty) }
    var controlsTitle: String {
        if !enabled { return t("显示操作栏", "Show controls") }
        return running || paused ? t("停止并关闭", "Stop & close") : t("关闭操作栏", "Close controls")
    }
    var controlsHelp: String {
        running || paused ? t("停止并关闭操作栏，清空本次进度", "Stop, close controls and reset progress") : controlsTitle
    }
    var stopTitle: String { t("停止并重置", "Stop & reset") }

    // Commit the workspace field before actions triggered outside its window.
    var commitField: (() -> Void)?
    var openSettings: (() -> Void)?
    @Published var receiveShortcut: ((Shortcut) -> Void)?
    var recording: Bool { receiveShortcut != nil }

    enum Phase: Equatable {
        case ready, countdown(Int), clicking, paused, finished
        var active: Bool {
            switch self {
            case .countdown, .clicking: return true
            default: return false
            }
        }
    }
    @Published var phase: Phase = .ready {
        didSet {
            if running != oldValue.active {
                if !running {
                    highlightedPoint = nil
                    setEscapeEnabled?(false)
                }
                updatePermissionTimer()
            }
        }
    }
    var running: Bool { phase.active }
    @Published var startDelay: Int = -1 {
        didSet { defaults.set(startDelay, forKey: "startDelay") }
    }
    var delaySeconds: Int { startDelay == -1 ? (followsPointer ? 3 : 0) : startDelay }
    @Published var pauseOnMove = false {
        didSet { defaults.set(pauseOnMove, forKey: "pauseOnMove") }
    }
    enum PauseReason { case manual, pointerMoved, obstructed }
    @Published private(set) var pauseReason = PauseReason.manual
    var pauseHint: String? {
        guard paused else { return nil }
        switch pauseReason {
        case .manual: return nil
        case .pointerMoved: return t("检测到鼠标移动，已自动暂停。", "Paused because the pointer moved.")
        case .obstructed: return t("点击位置被遮挡，请移开窗口或操作栏。", "Move the window or toolbar away from the target.")
        }
    }
    private var movementMonitors: [Any] = []
    private func watchMovement() -> Bool {
        guard pauseOnMove, !followsPointer else { return true }
        var displacement = CGPoint.zero
        let moved: (NSEvent) -> Void = { [weak self] event in
            guard let self, self.phase == .clicking,
                  event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) != Int64(ProcessInfo.processInfo.processIdentifier) else { return }
            displacement.x += event.deltaX
            displacement.y += event.deltaY
            if hypot(displacement.x, displacement.y) >= 4 { self.pause(.pointerMoved) }
        }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        guard let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: moved) else { return false }
        guard let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { moved($0); return $0 }) else {
            NSEvent.removeMonitor(global)
            return false
        }
        movementMonitors = [global, local]
        return true
    }

    var paused: Bool { phase == .paused }
    var finished: Bool { phase == .finished }
    var countdown: Int {
        if case let .countdown(seconds) = phase { return seconds }
        return 0
    }
    private var started: TimeInterval?
    private var accumulated: TimeInterval = 0
    private var activeTime: TimeInterval {
        accumulated + (started.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0)
    }
    var elapsed: Int { Int(activeTime) }
    var remaining: Int? { plan.duration.map { max(0, $0 - elapsed) } }
    var clockText: String {
        let seconds = finished ? elapsed : remaining ?? elapsed
        return String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    private func freezeTime() {
        if let started { accumulated += ProcessInfo.processInfo.systemUptime - started }
        started = nil
    }

    func refreshPermission() {
        let allowed = AXIsProcessTrusted()
        if trusted != allowed { trusted = allowed }
        if allowed { dismissPermissionGuide() }
        updatePermissionTimer()
        if running && !allowed {
            stop()
            message = t("辅助功能权限已关闭，点击已停止。", "Accessibility access was revoked. Clicking stopped.")
        }
    }
    @Published var plan: ClickPlan {
        didSet {
            if plan.duration == nil, let previous = oldValue.duration, ClickPlan.durationRange.contains(previous) {
                defaults.set(previous, forKey: "lastDuration")
            }
            if plan.cycles != oldValue.cycles, ClickPlan.fixedCyclesRange.contains(oldValue.cycles), !ClickPlan.fixedCyclesRange.contains(plan.cycles) {
                defaults.set(oldValue.cycles, forKey: "lastFixedCycles")
            }
            if plan.defaultDelay != oldValue.defaultDelay || plan.defaultHold != oldValue.defaultHold ||
                plan.duration != oldValue.duration || plan.defaultRadius != oldValue.defaultRadius || plan.cycles != oldValue.cycles {
                if plan.isValid { save() }
            }
        }
    }

    var canAddPoint: Bool {
        !running && !followsPointer && plan.points.count < ClickPlan.maximumPoints && plan.isValid
    }

    func setStopCondition(_ condition: ClickPlan.StopCondition) {
        commitField?()
        guard !running, condition != plan.stopCondition else { return }
        invalidInputs[.cycles] = nil
        invalidInputs[.duration] = nil
        var next = plan
        let cycles = defaults.integer(forKey: "lastFixedCycles")
        let duration = defaults.integer(forKey: "lastDuration")
        next.cycles = condition == .cycles ? (ClickPlan.fixedCyclesRange.contains(cycles) ? cycles : 10) : 0
        next.duration = condition == .duration ? (ClickPlan.durationRange.contains(duration) ? duration : 300) : nil
        plan = next
    }

    func delay(for rate: Int) -> Double? {
        guard rate > 0 else { return nil }
        let value = 1000 / Double(rate) - plan.defaultHold
        return ClickPoint.delayRange.contains(value) ? value : nil
    }

    func matchesRate(_ rate: Int) -> Bool {
        guard let delay = delay(for: rate) else { return false }
        return (delay * 100).rounded() == (plan.defaultDelay * 100).rounded()
    }

    func applyDefaults() {
        commitField?()
        guard !running, invalidInputs.isEmpty, plan.isValid else { return }
        if overlays?.isEditingPoint == true {
            message = t("请先保存或取消单个位置的编辑，再批量应用。", "Save or cancel the open target editor before applying defaults.")
            return
        }
        var copy = plan
        for index in copy.points.indices {
            copy.points[index].inheritsDefaults = true
        }
        plan = copy
        save()
    }
    let pointerOverlay = PointerOverlay()
    @Published var areaEnabled = false {
        didSet { defaults.set(areaEnabled, forKey: "areaEnabled") }
    }
    @Published var pointerArea: PointerArea? {
        didSet {
            if pointerArea == nil { areaEnabled = false }
            defaults.set(pointerArea.flatMap { try? JSONEncoder().encode($0) }, forKey: "pointerArea")
        }
    }
    @Published var showPulse = true {
        didSet { defaults.set(showPulse, forKey: "showPulse") }
    }
    @Published var showOutline = true {
        didSet { defaults.set(showOutline, forKey: "showOutline") }
    }

    func permitsClick(at point: CGPoint) -> Bool {
        guard followsPointer && areaEnabled else { return true }
        return pointerArea?.rect.contains(point) == true
    }

    @Published var followsPointer = false {
        didSet {
            guard followsPointer != oldValue else { return }
            stop()
            if followsPointer { invalidInputs[.radius] = nil }
            defaults.set(followsPointer, forKey: "follow")
        }
    }
    @Published var holdToRun = false {
        didSet { defaults.set(holdToRun, forKey: "holdToRun") }
    }
    @Published var runKey = Shortcut.run
    @Published var captureKey = Shortcut.capture
    @Published private(set) var stopKeysFailed = false
    @Published var runKeyAvailable = true {
        didSet { if runKeyAvailable { stopKeysFailed = false } }
    }
    @Published var captureKeyAvailable = true
    var registerKey: ((Shortcut, Bool) -> Bool)?
    private var keyDown = false
    private var heldRun = false

    func handleRunKey(pressed: Bool) {
        guard pressed != keyDown else { return }
        keyDown = pressed
        if !pressed {
            if heldRun { pause() }
            heldRun = false
        } else if holdToRun && !running {
            if overlays?.hasPendingChanges == true {
                message = t("请先保存或取消位置编辑，再按住快捷键运行。", "Save or cancel your edits before holding the run shortcut.")
                return
            }
            start()
            heldRun = running
        } else {
            toggleRunning()
        }
    }

    @discardableResult
    func changeKey(_ key: Shortcut, capture: Bool, report: Bool = true) -> Bool {
        if key == (capture ? captureKey : runKey), capture ? captureKeyAvailable : runKeyAvailable { return true }
        guard !running, !keyDown, key != (capture ? runKey : captureKey),
              registerKey?(key, capture) == true else {
            if report { message = t("快捷键不可用，请松开按键或选择其他组合。", "Shortcut unavailable. Release the keys or choose another combination.") }
            return false
        }
        if capture { captureKey = key; captureKeyAvailable = true }
        else { runKey = key; runKeyAvailable = true }
        defaults.set(key.value, forKey: capture ? "captureKey" : "runKey")
        return true
    }

    @Published var enabled = false
    @Published var globalEscapeAvailable = false
    @Published var targetsVisible = true
    @Published var completedClicks = 0
    @Published var completedCycles = 0
    @Published var trusted = AXIsProcessTrusted()
    @Published private var alertMessage: String?
    var message: String? {
        get { alertMessage }
        set {
            if let newValue, overlays?.presentFeedback(newValue, requiresPermission: !trusted) == true { return }
            alertMessage = newValue
        }
    }
    @Published var selection: UUID? {
        didSet { overlays?.redrawHighlights(oldValue, selection) }
    }
    @Published private var deleted: [(point: ClickPoint, index: Int)] = []
    var canUndoDelete: Bool { !running && !followsPointer && !deleted.isEmpty && plan.points.count < ClickPlan.maximumPoints }
    var activeCount: Int { plan.points.lazy.filter { !$0.disabled }.count }
    var hasTargets: Bool { !needsRecovery && (followsPointer || plan.points.contains { !$0.disabled }) }

    @Published private(set) var highlightedPoint: UUID? {
        didSet { overlays?.redrawHighlights(oldValue, highlightedPoint) }
    }

    func highlight(_ id: UUID, active: Bool) {
        guard !running else { return }
        if active { highlightedPoint = id }
        else if highlightedPoint == id { highlightedPoint = nil }
    }

    var stopHelp: String {
        t("停止点击并清空本次执行进度", "Stop clicking and clear run progress")
    }
    var setEscapeEnabled: ((Bool) -> Void)?
    var openMain: (() -> Void)?
    var overlays: OverlayController?
    private var progress = ClickProgress()
    private var activePlan: ClickPlan?
    private var task: Task<Void, Never>?
    private var pressed: (CGPoint, CGMouseButton)?
    private var permissionTimer: Timer?
    private let monitorPermissions: Bool

    private let permissionWindows = NSHashTable<NSWindow>.weakObjects()

    func observePermissionWindow(_ window: NSWindow) {
        guard monitorPermissions else { return }
        permissionWindows.add(window)
        updatePermissionTimer()
    }

    private func updatePermissionTimer() {
        guard monitorPermissions else { return }
        let needsPolling = running || (!trusted && NSApp != nil && !NSApp.isHidden && permissionWindows.allObjects.contains {
            $0.isVisible && !$0.isMiniaturized && $0.occlusionState.contains(.visible)
        })
        guard needsPolling else {
            permissionTimer?.invalidate()
            permissionTimer = nil
            return
        }
        guard permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            Task { @MainActor in self.refreshPermission() }
        }
    }
    private let defaults: UserDefaults
    let hadSavedPlan: Bool
    private let storageKey = "clicker.plan.v2"
    @Published var displays = Display.connected
    @Published private(set) var needsRecovery = false

    init(defaults: UserDefaults = .standard, monitorPermissions: Bool = true) {
        self.defaults = defaults
        self.monitorPermissions = monitorPermissions
        let existing = defaults.object(forKey: storageKey)
        hadSavedPlan = existing != nil
        if let data = existing as? Data,
           let stored = try? JSONDecoder().decode(ClickPlan.self, from: data), stored.isValid {
            plan = stored
        } else {
            plan = ClickPlan()
            let frame = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            plan.points = [ClickPoint(x: frame.midX, y: frame.midY)]
            needsRecovery = existing != nil
        }
        if let data = defaults.data(forKey: "pointerArea"),
           let area = try? JSONDecoder().decode(PointerArea.self, from: data),
           area.rect.size.width >= 4, area.rect.size.height >= 4,
           area.rect.width < CGFloat(Int.max), area.rect.height < CGFloat(Int.max),
           area.display.frame.contains(area.rect) {
            pointerArea = area
        }
        areaEnabled = defaults.bool(forKey: "areaEnabled")
        showPulse = defaults.object(forKey: "showPulse") as? Bool ?? true
        showOutline = defaults.object(forKey: "showOutline") as? Bool ?? true
        followsPointer = defaults.bool(forKey: "follow")
        if let delay = defaults.object(forKey: "startDelay") as? Int, [0, 1, 3, 5].contains(delay) { startDelay = delay }
        pauseOnMove = defaults.bool(forKey: "pauseOnMove")
        holdToRun = defaults.bool(forKey: "holdToRun")
        runKey = Shortcut.load(defaults.string(forKey: "runKey")) ?? .run
        captureKey = Shortcut.load(defaults.string(forKey: "captureKey")) ?? .capture
        selection = plan.points.first?.id
        if existing == nil || needsRecovery {
            var point = plan.points[0]
            if bindDisplay(&point) {
                plan.points[0] = point
                if existing == nil { save() }
            }
        }
        guard monitorPermissions else { return }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshPermission() }
        }
        for name in [NSWindow.didChangeOcclusionStateNotification, NSApplication.didHideNotification,
                     NSApplication.didUnhideNotification, NSWindow.willCloseNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.updatePermissionTimer() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.stop() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stop()
                self?.pointerOverlay.dismiss()
                self?.displays = Display.connected
                self?.overlays?.refresh()
            }
        }
    }

    func confirmRecovery() {
        guard needsRecovery, plan.isValid else { return }
        defaults.set(defaults.object(forKey: storageKey), forKey: storageKey + ".backup")
        needsRecovery = false
        save()
    }

    func save() {
        guard !needsRecovery else { return }
        guard plan.isValid else { message = t("参数超出范围，请检查后再保存。", "Some values are out of range. Check your settings."); return }
        if (paused || finished) && activePlan != plan { stop() }
        do { defaults.set(try JSONEncoder().encode(plan), forKey: storageKey) }
        catch { message = t("设置保存失败：", "Could not save settings: ") + error.localizedDescription }
    }

    private var guide: PermissionGuideTracker?

    private func dismissPermissionGuide() {
        guide?.stop()
        guide = nil
    }

    func requestPermission() {
        refreshPermission()
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"),
              NSWorkspace.shared.open(url) else {
            message = t("请手动打开「系统设置 → 隐私与安全性 → 辅助功能」。", "Open System Settings → Privacy & Security → Accessibility manually.")
            return
        }
        let app = Bundle.main.bundleURL
        guard !trusted, app.pathExtension == "app" else { return }
        dismissPermissionGuide()
        let panel = permissionPanel(engine: self, app: app) { [weak self] in self?.dismissPermissionGuide() }
        guide = PermissionGuideTracker(panel: panel)
        observePermissionWindow(panel)
    }

    func setEnabled(_ value: Bool) {
        if !value { stop() }
        enabled = value
        if value { overlays?.show() }
        else { overlays?.hide() }
    }

    func freePosition(in frame: CGRect, near origin: CGPoint? = nil) -> CGPoint? {
        let bounds = frame.insetBy(dx: 32, dy: 32)
        let center = origin ?? CGPoint(x: frame.midX, y: frame.midY)
        for ring in 0...8 {
            for y in -ring...ring {
                for x in -ring...ring where max(abs(x), abs(y)) == ring {
                    let pos = CGPoint(x: center.x + CGFloat(x * 66), y: center.y + CGFloat(y * 66))
                    if bounds.contains(pos), overlays?.coversControl(pos) != true,
                       !plan.points.contains(where: { abs($0.x - pos.x) < 64 && abs($0.y - pos.y) < 64 }) {
                        return pos
                    }
                }
            }
        }
        return nil
    }

    private func available(_ pos: CGPoint) -> Bool {
        overlays?.coversControl(pos) != true &&
            !plan.points.contains { hypot($0.x - pos.x, $0.y - pos.y) < 1 }
    }

    func addPoint(at captured: CGPoint? = nil) {
        commitField?()
        guard canAddPoint else { return }
        let frame = NSScreen.main?.visibleFrame ?? .zero
        guard let pos = captured ?? freePosition(in: frame),
              available(pos) else {
            message = t("位置已占用，请移动指针或操作栏。", "Position occupied. Move the pointer or toolbar.")
            return
        }
        var point = ClickPoint(x: pos.x, y: pos.y)
        guard bindDisplay(&point) else {
            message = t("找不到所在屏幕，请重新取点。", "Display unavailable. Capture the position again.")
            return
        }
        point.delay = plan.defaultDelay
        point.hold = plan.defaultHold
        point.radius = plan.defaultRadius
        plan.points.append(point)
        selection = point.id
        if captured != nil {
            targetsVisible = true
            if !enabled { setEnabled(true) }
        }
        save()
        overlays?.refresh()
    }

    func deletePoint(_ id: UUID? = nil) {
        guard !running, plan.points.count > 1 else { return }
        guard let target = id ?? selection else { return }
        guard let index = plan.points.firstIndex(where: { $0.id == target }) else { return }
        overlays?.closeEditorIfDeleting(target)
        deleted.append((plan.points.remove(at: index), index))
        if deleted.count > ClickPlan.maximumPoints { deleted.removeFirst() }
        selection = plan.points[min(index, plan.points.count - 1)].id
        save()
        overlays?.refresh()
    }

    func undoDelete() {
        undoDelete(on: NSScreen.screens.map { $0.frame })
    }

    func undoDelete(on screens: [CGRect]) {
        guard canUndoDelete, var item = deleted.last else { return }
        let original = CGPoint(x: item.point.x, y: item.point.y)
        let screen = screens.first { $0.contains(original) }
        if !unavailable(item.point) && (screen == nil || !available(original)) {
            guard let frame = screen ?? screens.first,
                  let pos = screen.flatMap({ freePosition(in: $0, near: original) }) ?? freePosition(in: frame) else {
                message = t("没有可用位置，请腾出空间后再次撤销。", "No free position. Make space and retry undo.")
                return
            }
            item.point.x = pos.x
            item.point.y = pos.y
            guard bindDisplay(&item.point) else { return }
            message = t("原位置不可用，已在空闲处恢复，请确认坐标。", "Restored at a free location. Check the new coordinates.")
        }
        deleted.removeLast()
        plan.points.insert(item.point, at: min(item.index, plan.points.count))
        selection = item.point.id
        save()
        overlays?.refresh()
    }

    func moveTarget(_ id: UUID, up: Bool) {
        let points = plan.points
        guard let index = points.firstIndex(where: { $0.id == id }),
              points.indices.contains(index + (up ? -1 : 1)) else { return }
        let before = up ? index - 1 : index + 2
        reorder(id, before: points.indices.contains(before) ? points[before].id : nil)
    }

    func reorder(_ id: UUID, before next: UUID?) {
        guard !running, !followsPointer, id != next,
              let from = plan.points.firstIndex(where: { $0.id == id }),
              overlays?.finishEditing() != false else { return }
        var points = plan.points
        let point = points.remove(at: from)
        points.insert(point, at: points.firstIndex { $0.id == next } ?? points.endIndex)
        plan.points = points
        selection = id
        save()
        overlays?.refresh()
    }

    func togglePoint(_ id: UUID) {
        guard !running, !followsPointer, let i = plan.points.firstIndex(where: { $0.id == id }),
              overlays?.finishEditing() != false else { return }
        plan.points[i].disabled.toggle()
        selection = id
        save()
        overlays?.refresh()
    }

    func updatePoint(_ point: ClickPoint) {
        guard !running, point.isValid, let index = plan.points.firstIndex(where: { $0.id == point.id }) else { return }
        var updated = point
        // Parameter edits must not undo a target dragged while its editor was open.
        updated.x = plan.points[index].x
        updated.y = plan.points[index].y
        updated.displayID = plan.points[index].displayID
        updated.displayFrame = plan.points[index].displayFrame
        plan.points[index] = updated
        save()
        overlays?.refresh()
    }

    func movePoint(_ id: UUID, to point: CGPoint) {
        guard !running, let index = plan.points.firstIndex(where: { $0.id == id }) else { return }
        var moved = plan.points[index]
        moved.x = point.x
        moved.y = point.y
        guard bindDisplay(&moved) else {
            overlays?.refresh()
            message = t("位置超出屏幕，已保留原位置。", "Outside the display. Original position kept.")
            return
        }
        plan.points[index] = moved
        selection = id
        save()
    }

    private func checkDisplays() -> Bool {
        if monitorPermissions { displays = Display.connected }
        if followsPointer && areaEnabled && pointerArea == nil {
            message = t("无法读取点击范围，请重新框选。", "Could not load the click area. Select it again.")
            return false
        }
        if followsPointer, areaEnabled, let pointerArea, !displays.contains(pointerArea.display) || !pointerArea.display.frame.contains(pointerArea.rect) || pointerArea.rect.isEmpty {
            message = t("显示器布局已变，请重新框选点击范围。", "Display layout changed. Select the click area again.")
            return false
        }
        guard !followsPointer, plan.points.contains(where: { !$0.disabled && unavailable($0) }) else { return true }
        message = t("显示器不可用或布局已变。请确认位置、恢复显示器布局或停用对应位置。", "Display missing or layout changed. Confirm positions, restore the display layout or disable affected targets.")
        return false
    }

    var runActionTitle: String {
        if followsPointer { return running ? t("取消", "Cancel") : t("开始", "Start") }
        return running ? t("暂停", "Pause") : (paused ? t("继续", "Resume") : finished ? t("重新开始", "Run again") : t("开始点击", "Start clicking"))
    }
    var runSymbol: String { running ? (followsPointer ? "stop.fill" : "pause.fill") : "play.fill" }
    var statusTitle: String {
        switch phase {
        case .ready: return t("准备就绪", "Ready")
        case .countdown(let seconds): return t("\(seconds) 秒后开始", "Starting in \(seconds)s")
        case .clicking: return t("正在点击", "Clicking")
        case .paused: return t("已暂停", "Paused")
        case .finished: return t("执行完成", "Completed")
        }
    }
    var visibilitySymbol: String { targetsVisible ? "eye.slash" : "eye" }

    func toggleRunning(fromButton: Bool = false) { running ? pause() : start(fromButton: fromButton) }

    func pause(_ reason: PauseReason = .manual) {
        guard running else { return }
        if followsPointer { stop(); return }
        heldRun = false
        freezeTime()
        cancelPendingClick()
        pauseReason = reason
        phase = .paused
        overlays?.refresh()
    }

    var executionPlan: ClickPlan {
        var result = plan
        if !followsPointer {
            result.points = plan.points.compactMap { $0.disabled ? nil : plan.resolved($0) }
            return result
        }
        var point = ClickPoint(x: 0, y: 0)
        point.delay = plan.defaultDelay
        point.hold = plan.defaultHold
        result.points = [point]
        return result
    }

    func checkObstruction(_ blocked: Bool) -> Bool {
        guard blocked else { return false }
        pause(.obstructed)
        message = t("操作栏挡住了点击位置。请移开操作栏或鼠标再试。", "The toolbar covers the click location. Move the toolbar or pointer, then try again.")
        return true
    }

    func retryStopKeys() {
        guard stopKeysFailed, !running, !recording else { return }
        if changeKey(runKey, capture: false, report: false) { return }
        if registerStopKey() { setEscapeEnabled?(false) }
    }

    private func registerStopKey() -> Bool {
        setEscapeEnabled?(true)
        stopKeysFailed = !globalEscapeAvailable && !runKeyAvailable
        guard !stopKeysFailed else {
            setEscapeEnabled?(false)
            message = t("Esc 和运行快捷键均不可用，请先在设置中恢复快捷键。", "Esc and run shortcut unavailable. Restore a shortcut in Settings.")
            return false
        }
        return true
    }

    func prepareSafeguards() -> Bool {
        guard registerStopKey() else { return false }
        guard watchMovement() else {
            setEscapeEnabled?(false)
            message = t("无法监听鼠标移动，请重新授权或关闭移动暂停。", "Cannot monitor movement. Check access or turn off pause on movement.")
            return false
        }
        return true
    }

    func start(fromButton: Bool = false) {
        guard !needsRecovery else {
            overlays?.showMain()
            return
        }
        guard !running, !recording, !pointerOverlay.selecting else { return }
        guard invalidInputs.isEmpty else {
            message = t("请修正或还原默认点击参数中的无效数值。", "Correct or restore invalid values in default click settings.")
            return
        }
        guard overlays?.finishEditing() != false else { return }
        commitField?()
        guard hasTargets else { message = t("请至少启用一个点击位置。", "Enable at least one target."); return }
        refreshPermission()
        guard trusted else { message = t("请先在系统设置中允许“自动点击器”使用辅助功能。", "Allow Auto Clicker in System Settings → Privacy & Security → Accessibility first."); return }
        guard plan.isValid else { message = t("点击参数无效，请检查各项数值。", "Invalid click settings. Check the values before starting."); return }
        guard checkDisplays() else { return }
        if !enabled { setEnabled(true) }
        if !followsPointer && checkObstruction(plan.points.contains { !$0.disabled && overlays?.coversControl(CGPoint(x: $0.x, y: $0.y)) == true }) { return }
        guard prepareSafeguards() else { return }
        if !paused || activePlan != plan {
            accumulated = 0
            progress = ClickProgress()
            completedClicks = 0
            completedCycles = 0
        }

        highlightedPoint = nil
        let delay = fromButton ? delaySeconds : 0
        let needsCountdown = delay > 0
        activePlan = plan
        let snapshot = executionPlan
        if followsPointer, areaEnabled, showOutline, let pointerArea { pointerOverlay.show(pointerArea.rect) }
        phase = needsCountdown ? .countdown(delay) : .clicking
        overlays?.refresh()
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try Task.checkCancellation()
                if needsCountdown {
                    for remaining in (0..<delay).reversed() {
                        try await self.wait(1)
                        try Task.checkCancellation()
                        if remaining > 0 { self.phase = .countdown(remaining) }
                    }
                    self.phase = .clicking
                }
                self.started = ProcessInfo.processInfo.systemUptime
                let showStep = !self.followsPointer && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                    && snapshot.points.allSatisfy { $0.delay - $0.randomDelay + $0.hold >= 250 }
                while !Task.isCancelled {
                    let point = snapshot.points[self.progress.pointIndex]
                    if showStep && self.highlightedPoint != point.id {
                        self.highlightedPoint = point.id
                    }
                    try await self.wait(point.waitingTime(randomUnit: Double.random(in: -1...1)))
                    try Task.checkCancellation()
                    let center = self.followsPointer ? NSEvent.mouseLocation : CGPoint(x: point.x, y: point.y)
                    guard self.permitsClick(at: center) else { continue }
                    let location = self.followsPointer ? center : point.location(angle: Double.random(in: 0...(2 * .pi)), unitRadius: Double.random(in: 0...1))
                    let screenHeight = NSScreen.screens.first?.frame.maxY ?? 0
                    guard self.followsPointer || !self.unavailable(point),
                          let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) else {
                        throw NSError(domain: "Clicker", code: 2, userInfo: [NSLocalizedDescriptionKey: self.t("找不到点击位置所在的屏幕，请重新摆放位置。", "The target screen is unavailable. Reposition the target.")])
                    }
                    let safe = CGPoint(x: min(screen.frame.maxX - 1, max(screen.frame.minX, location.x)), y: min(screen.frame.maxY - 1, max(screen.frame.minY, location.y)))
                    guard self.permitsClick(at: safe) else { continue }
                    let quartz = CGPoint(x: safe.x, y: screenHeight - safe.y)
                    let button: CGMouseButton = point.kind == .right ? .right : .left
                    for click in 1...(point.kind == .double ? 2 : 1) {
                        try Task.checkCancellation()
                        if self.pauseIfBlocked(at: safe) { return }
                        try self.checkDeadline()
                        try self.post(down: true, at: quartz, button: button, count: click)
                        self.pressed = (quartz, button)
                        if self.followsPointer && self.showPulse { self.pointerOverlay.flash(at: safe) }
                        try await self.wait(point.hold / 1000)
                        try self.post(down: false, at: quartz, button: button, count: click)
                        self.pressed = nil
                        if point.kind == .double && click == 1 { try await self.wait(0.04) }
                    }
                    self.completedClicks += 1
                    let finished = self.progress.advance(in: snapshot)
                    if self.completedCycles != self.progress.completedCycles {
                        self.completedCycles = self.progress.completedCycles
                    }
                    if finished { self.finishRun(completed: true); return }
                }
            } catch is TimeLimit { self.finishRun(completed: true); return }
            catch is CancellationError {
            } catch { self.message = error.localizedDescription }
            // A cancelled older task must not stop a newly started run.
            if !Task.isCancelled { self.finishRun() }
        }
    }

    private func pauseIfBlocked(at point: CGPoint) -> Bool {
        if checkObstruction(overlays?.coversControl(point) == true) { return true }
        // Look through click-through markers, but stop at the first receiving window.
        var above = 0
        while true {
            let number = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: above)
            guard number > 0, number != above, let window = NSApp.window(withWindowNumber: number) else { return false }
            if window.ignoresMouseEvents { above = number; continue }
            pause(.obstructed)
            message = t("自动点击器窗口挡住了点击位置。请移开窗口或鼠标后重试。", "Auto Clicker covers the click location. Move the window or pointer before retrying.")
            return true
        }
    }

    private struct TimeLimit: Error {}
    private var budget: TimeInterval {
        guard started != nil, let limit = activePlan?.duration else { return .infinity }
        return max(0, Double(limit) - activeTime)
    }

    private func checkDeadline() throws {
        try Task.checkCancellation()
        if budget <= 0 { throw TimeLimit() }
    }

    private func wait(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(min(seconds, budget) * 1_000_000_000))
        try checkDeadline()
    }

    private func post(down: Bool, at location: CGPoint, button: CGMouseButton, count: Int = 1) throws {
        let type: CGEventType = button == .right ? (down ? .rightMouseDown : .rightMouseUp) : (down ? .leftMouseDown : .leftMouseUp)
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: button) else {
            throw NSError(domain: "Clicker", code: 1, userInfo: [NSLocalizedDescriptionKey: t("无法创建鼠标事件，已停止执行。", "Could not create a mouse event. Clicking has stopped.")])
        }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(count))
        event.post(tap: .cghidEventTap)
    }

    private func cancelPendingClick() {
        movementMonitors.forEach { NSEvent.removeMonitor($0) }
        movementMonitors.removeAll()
        task?.cancel()
        task = nil
        if let (location, button) = pressed { try? post(down: false, at: location, button: button) }
        pressed = nil
    }

    private func finishRun(completed: Bool = false) {
        pointerOverlay.clear(completed: completed)
        heldRun = false
        freezeTime()
        cancelPendingClick()
        phase = completed ? .finished : .ready
        if !finished { activePlan = nil }
        progress = ClickProgress()
        overlays?.refresh()
    }

    func stop() {
        finishRun()
        accumulated = 0
        completedClicks = 0
        completedCycles = 0
    }
}
