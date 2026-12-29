import AppKit
import SwiftUI
import ClickerCore

// Offscreen rendering of the real SwiftUI views, without sending mouse events.
@main
struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.applicationIconImage = NSImage(contentsOfFile: "Resources/AppIcon.png")
        let defaults = UserDefaults.standard
        let originalAppearance = defaults.object(forKey: "appearance")
        let originalLanguage = defaults.object(forKey: "language")
        defer {
            if let originalAppearance { defaults.set(originalAppearance, forKey: "appearance") } else { defaults.removeObject(forKey: "appearance") }
            if let originalLanguage { defaults.set(originalLanguage, forKey: "language") } else { defaults.removeObject(forKey: "language") }
        }
        let suite = "preview." + UUID().uuidString
        let previewDefaults = UserDefaults(suiteName: suite)!
        defer { previewDefaults.removePersistentDomain(forName: suite) }
        let engine = ClickEngine(defaults: previewDefaults, monitorPermissions: false)
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let icon = NSImage(contentsOfFile: "Resources/AppIcon.png") { NSApp.applicationIconImage = icon }
        let notes = try String(contentsOfFile: "CHANGELOG.md", encoding: .utf8)
        let versions = notes.components(separatedBy: "\n## [").dropFirst()
            .map { String($0.prefix { $0 != "]" }) }.filter { $0 != "Unreleased" }
        guard versions.count >= 2 else { throw CocoaError(.fileReadCorruptFile) }
        let latest = versions[0], previous = versions[1]
        for (name, page, appearance, language) in [
            ("permission-light-zh", "workspace", AppearanceMode.light, AppLanguage.zh),
            ("permission-help-zh", "workspace", .light, .zh),
            ("permission-help-en", "workspace", .dark, .en),
            ("permission-dark-en", "workspace", .dark, .en),
            ("timing-invalid-zh", "timing", .dark, .zh),
            ("timing-invalid-en", "timing", .light, .en),
            ("timing-dark-en", "timing", .dark, .en),
            ("pointer-running-zh", "workspace", .light, .zh),
            ("pointer-dark-en", "workspace", AppearanceMode.dark, AppLanguage.en),
            ("pointer-light-zh", "workspace", .light, .zh),
            ("single-light-zh", "single", .light, .zh),
            ("single-dark-en", "single", .dark, .en),
            ("workspace-retry-zh", "workspace", .light, .zh),
            ("workspace-retry-en", "workspace", .dark, .en),
            ("workspace-light-zh", "workspace", AppearanceMode.light, AppLanguage.zh),
            ("workspace-off-zh", "workspace", .light, .zh),
            ("workspace-missing-en", "workspace", .dark, .en),
            ("workspace-narrow-en", "narrow", .light, .en),
            ("workspace-dark-en", "workspace", .dark, .en),
            ("workspace-running-en", "workspace", .dark, .en),
            ("workspace-paused-dark-zh", "workspace", .dark, .zh),
            ("workspace-paused-zh", "workspace", .light, .zh),
            ("upgrade-dark-en", "upgrade", .dark, .en),
            ("upgrade-light-zh", "upgrade", .light, .zh),
            ("settings-update-dark-en", "settings", .dark, .en),
            ("settings-update-light-zh", "settings", .light, .zh),
            ("settings-dark-en", "settings", .dark, .en),
            ("timing-light-en", "timing", .light, .en),
            ("settings-light-zh", "settings", .light, .zh),
            ("timing-light-zh", "timing", .light, .zh)
        ] {
            engine.trusted = !name.contains("permission"); engine.appearance = appearance; engine.language = language
            engine.followsPointer = name.hasPrefix("pointer")
            engine.displays = [Display(id: "preview", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
            engine.pointerArea = name == "pointer-running-zh" || name == "pointer-dark-en"
                ? PointerArea(display: engine.displays[0], from: CGPoint(x: 120, y: 180), to: CGPoint(x: 600, y: 500)) : nil
            engine.areaEnabled = engine.pointerArea != nil
            engine.holdToRun = name.hasPrefix("pointer-") || page == "narrow"
            engine.runKeyAvailable = !name.contains("retry")
            engine.globalEscapeAvailable = engine.runKeyAvailable
            if !engine.runKeyAvailable {
                precondition(!engine.prepareSafeguards())
                engine.message = nil
            }
            engine.plan.duration = page == "timing" ? 300 : nil
            engine.plan.points = [page == "single" ? ClickPoint(x: 960, y: 540) : ClickPoint(x: 1466, y: 436)]
            engine.selection = engine.plan.points[0].id
            if name.hasPrefix("workspace-") {
                var second = ClickPoint(x: 820, y: 360)
                second.kind = .double
                second.inheritsDefaults = false
                second.delay = 100
                second.repetitions = 2
                engine.plan.points.append(second)
                var third = ClickPoint(x: 630, y: 448)
                third.kind = .right
                engine.plan.points.append(third)
                if page == "narrow" {
                    engine.plan.points.append(ClickPoint(x: 128, y: 266))
                    engine.plan.points.append(ClickPoint(x: 736, y: 188))
                }
            }
            for index in engine.plan.points.indices {
                var point = engine.plan.points[index]
                precondition(engine.bindDisplay(&point))
                point.disabled = name.contains("-off-")
                if name.contains("missing") && index == 1 { point.displayID = "disconnected" }
                engine.plan.points[index] = point
            }
            engine.plan.defaultDelay = name == "timing-dark-en" ? 3600000 : 90
            if page == "single" { engine.plan.defaultDelay = ClickPlan().defaultDelay }
            engine.plan.cycles = name == "timing-dark-en" ? 1000000 : 0
            if engine.plan.cycles != 0 { engine.plan.duration = nil }
            engine.phase = name.contains("running") ? .clicking : name.contains("paused") ? .paused : .ready
            engine.enabled = engine.paused || engine.running
            engine.completedClicks = engine.paused ? 12 : 0
            engine.completedCycles = engine.paused ? 6 : 0
            engine.invalidInputs = name.hasPrefix("timing-invalid") ? [.delay: "0", .duration: "0"] : [:]
            let update = name.hasPrefix("settings-update")
            let content: AnyView
            if page == "upgrade" {
                guard let upgrade = Upgrade(current: latest, previous: previous, english: engine.isEnglish, notes: notes)
                else { throw CocoaError(.fileReadCorruptFile) }
                content = AnyView(UpgradeView(engine: engine, upgrade: upgrade))
            } else if page == "settings" {
                let updates = UpdateCheck(version: update ? previous : latest, status: update ? .available(latest) : .idle)
                content = AnyView(PreferencesView(engine: engine, updates: updates))
            } else {
                content = AnyView(MainView(engine: engine, expanded: page == "timing", help: name.contains("permission-help"),
                    installationURL: URL(fileURLWithPath: "/Applications/自动点击器.app")))
            }
            let view = NSHostingView(rootView: content)
            let size: CGSize
            switch page {
            case "narrow": size = MainView.minimumSize
            case "upgrade": size = view.fittingSize
            case "settings": size = CGSize(width: 500, height: update ? 846 : 800)
            case "timing": size = CGSize(width: 520, height: engine.invalidInputs.isEmpty ? 740 : 780)
            default: size = MainView.initialSize(followsPointer: engine.followsPointer)
            }
            view.frame = CGRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
            window.contentView = view
            window.appearance = NSApp.appearance
            view.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { fatalError("Could not render view") }
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
            if name == "pointer-light-zh" || name == "pointer-dark-en" {
                let editor = AreaView(size: size, engine: engine)
                editor.selection = language == .zh ? CGRect(x: 34, y: 116, width: 360, height: 188)
                    : CGRect(x: 194, y: 8, width: 324, height: 206)
                view.addSubview(editor)
                editor.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
                view.cacheDisplay(in: view.bounds, to: rep)
                try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("selection-" + name + ".png"))
                editor.removeFromSuperview()
            }
            window.orderOut(nil)
        }
        for (name, appearance, language) in [
            ("guide-light-zh", AppearanceMode.light, AppLanguage.zh),
            ("guide-dark-en", .dark, .en)
        ] {
            engine.appearance = appearance
            engine.language = language
            let panel = permissionPanel(engine: engine, app: URL(fileURLWithPath: "/Applications/自动点击器.app")) {}
            panel.appearance = NSApp.appearance
            let view = panel.contentView!
            view.layoutSubtreeIfNeeded()
            func hit(_ x: CGFloat, _ y: CGFloat) -> NSView? {
                let point = CGPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y)
                return view.hitTest(view.convert(point, to: view.superview))
            }
            let source = hit(60, 65)!
            precondition(source is NSDraggingSource && hit(view.bounds.width - 30, 65) === source && hit(80, 21) !== source && hit(8, 40) !== source, "Guide drag area missing")
            let drag = permissionDragImage(for: source)!
            precondition(drag.size.width > 8 * drag.size.height && drag.size.width < source.bounds.width)
            try NSBitmapImageRep(data: drag.tiffRepresentation!)!.representation(using: .png, properties: [:])!
                .write(to: folder.appendingPathComponent(name + "-drag.png"))
            precondition(hit(view.bounds.width - 27, 21) !== source, "Close button blocked")
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
        }
        engine.enabled = false
        engine.plan.duration = nil
        engine.followsPointer = false
        engine.language = .zh
        // Reuse the actual panel across modes. A new host for each case hides stale-width bugs.
        let controller = OverlayController(engine: engine, defaults: previewDefaults)
        for (name, running, paused, appearance) in [
            ("toolbar-pointer-en", false, false, .dark),
            ("toolbar-pointer", false, false, AppearanceMode.light),
            ("toolbar-pointer-running", true, false, .dark),
            ("toolbar-ready", false, false, AppearanceMode.light),
            ("toolbar-running", true, false, .light),
            ("toolbar-paused", false, true, .light),
            ("toolbar-dark", true, false, .dark),
            ("toolbar-pointer-return", false, false, .light),
            ("toolbar-fixed-return", false, false, .light)
        ] {
            engine.followsPointer = name.hasPrefix("toolbar-pointer")
            engine.language = appearance == .dark ? .en : .zh
            engine.completedClicks = running || paused ? 1286 : 0
            engine.appearance = appearance
            engine.phase = running ? .clicking : paused ? .paused : .ready
            let panel = controller.toolbarPanel()
            let toolbar = panel.contentView!
            controller.refresh()
            panel.appearance = NSApp.appearance
            toolbar.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            let reference = NSHostingView(rootView: FloatingControls(engine: engine, controller: controller))
            let expected = ceil(reference.fittingSize.width)
            // GeometryReader reports mode changes asynchronously, sometimes after the first layout pass.
            let deadline = Date().addingTimeInterval(2)
            while toolbar.bounds.width != expected && Date() < deadline {
                toolbar.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            }
            print("\(name): panel \(panel.frame.width), content \(toolbar.bounds.width), expected \(expected)")
            guard toolbar.bounds.size == CGSize(width: expected, height: 52), panel.frame.size == toolbar.bounds.size else {
                throw NSError(domain: "Preview", code: 1, userInfo: [NSLocalizedDescriptionKey: "Clipped toolbar: \(name)"])
            }
            if name == "toolbar-pointer-return", let screen = NSScreen.main?.visibleFrame {
                panel.setFrameOrigin(CGPoint(x: screen.maxX - expected, y: screen.midY))
                controller.rememberPosition()
            }
            if name == "toolbar-fixed-return", let screen = NSScreen.main?.visibleFrame {
                let restored = OverlayController(engine: engine, defaults: previewDefaults)
                for frame in [panel.frame, restored.toolbarPanel().frame] {
                    precondition(abs(frame.maxX - screen.maxX) <= 1 && abs(frame.minY - screen.midY) <= 1,
                                 "Toolbar moved away from the saved screen edge")
                }
            }
            if name.hasSuffix("-return") { continue }
            let image = toolbar.bitmapImageRepForCachingDisplay(in: toolbar.bounds)!
            toolbar.cacheDisplay(in: toolbar.bounds, to: image)
            try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
            if name == "toolbar-ready" || name == "toolbar-running" {
                let target = TargetView(engine: engine, controller: controller, id: engine.plan.points[0].id, number: 1)
                let targetImage = target.bitmapImageRepForCachingDisplay(in: target.bounds)!
                target.cacheDisplay(in: target.bounds, to: targetImage)
                try targetImage.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(running ? "target-running.png" : "target-ready.png"))
            }
        }
        for (name, appearance, language) in [
            ("point-editor", AppearanceMode.light, AppLanguage.zh),
            ("point-editor-dark-en", .dark, .en),
            ("point-editor-advanced", .dark, .zh),
            ("point-editor-paused", .dark, .zh),
            ("point-editor-invalid", .light, .en)
        ] {
            engine.language = language
            engine.phase = .ready
            engine.appearance = appearance
            let point = engine.plan.points[0]
            let draft = PointDraft(point)
            if name.contains("paused") {
                engine.phase = .paused
                draft.repetitionText = "2"
            }
            if name.contains("invalid") { draft.repetitionText = "100001" }
            let editor = NSHostingView(rootView: PointEditor(engine: engine, draft: draft, close: {},
                                                            tab: name.contains("advanced") ? 1 : 0))
            editor.frame = CGRect(origin: .zero, size: PointEditor.contentSize)
            let window = NSWindow(contentRect: editor.frame, styleMask: [.titled], backing: .buffered, defer: false)
            window.appearance = NSApp.appearance
            window.contentView = editor
            editor.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            let rep = editor.bitmapImageRepForCachingDisplay(in: editor.bounds)!
            editor.cacheDisplay(in: editor.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
        }
    }
}
