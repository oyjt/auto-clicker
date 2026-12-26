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
        for (name, page, appearance, language) in [
            ("permission-light-zh", "workspace", AppearanceMode.light, AppLanguage.zh),
            ("permission-dark-en", "workspace", .dark, .en),
            ("timing-dark-en", "timing", .dark, .en),
            ("pointer-dark-en", "workspace", AppearanceMode.dark, AppLanguage.en),
            ("pointer-light-zh", "workspace", .light, .zh),
            ("workspace-light-zh", "workspace", AppearanceMode.light, AppLanguage.zh),
            ("workspace-dark-en", "workspace", .dark, .en),
            ("workspace-paused-dark-zh", "workspace", .dark, .zh),
            ("workspace-paused-zh", "workspace", .light, .zh),
            ("settings-dark-en", "settings", .dark, .en),
            ("timing-light-en", "timing", .light, .en),
            ("settings-light-zh", "settings", .light, .zh),
            ("timing-light-zh", "timing", .light, .zh)
        ] {
            engine.trusted = !name.contains("permission"); engine.appearance = appearance; engine.language = language
            engine.followsPointer = name.hasPrefix("pointer")
            engine.displays = [Display(id: "preview", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
            engine.globalEscapeAvailable = true
            engine.plan.duration = page == "timing" ? 300 : nil
            engine.plan.points = [ClickPoint(x: 1466, y: 436)]
            engine.selection = engine.plan.points[0].id
            if name.hasPrefix("workspace-") {
                var second = ClickPoint(x: 820, y: 360)
                second.kind = .double
                second.inheritsDefaults = false
                second.delay = 100
                engine.plan.points.append(second)
            }
            for index in engine.plan.points.indices {
                var point = engine.plan.points[index]
                precondition(engine.bindDisplay(&point))
                engine.plan.points[index] = point
            }
            engine.phase = name.contains("paused") ? .paused : .ready
            engine.enabled = engine.paused
            engine.completedClicks = engine.paused ? 12 : 0
            engine.completedCycles = engine.paused ? 6 : 0
            let view = NSHostingView(rootView: page == "settings" ? AnyView(PreferencesView(engine: engine, version: Bundle(path: "build/自动点击器.app")?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")) : AnyView(MainView(engine: engine, expanded: page == "timing")))
            view.frame = CGRect(x: 0, y: 0, width: 500, height: page == "workspace" ? 554 : (page == "settings" ? 800 : 940))
            let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
            window.contentView = view
            window.appearance = NSApp.appearance
            view.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { fatalError("Could not render view") }
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
            window.orderOut(nil)
        }
        engine.plan.duration = nil
        engine.followsPointer = false
        engine.language = .zh
        for (name, running, paused, appearance) in [
            ("toolbar-ready", false, false, AppearanceMode.light),
            ("toolbar-running", true, false, .light),
            ("toolbar-paused", false, true, .light),
            ("toolbar-dark", true, false, .dark)
        ] {
            engine.language = appearance == .dark ? .en : .zh
            engine.completedClicks = running || paused ? 1286 : 0
            engine.appearance = appearance
            engine.phase = running ? .clicking : paused ? .paused : .ready
            let controller = OverlayController(engine: engine)
            let toolbar = NSHostingView(rootView: FloatingControls(engine: engine, controller: controller))
            toolbar.frame = CGRect(origin: .zero, size: ToolbarLayout.size)
            let panel = FloatingPanel(size: toolbar.frame.size)
            panel.contentView = toolbar
            panel.appearance = NSApp.appearance
            toolbar.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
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
        engine.language = .zh
        engine.phase = .ready
        engine.appearance = .light
        let point = engine.plan.points[0]
        let editor = NSHostingView(rootView: PointEditor(engine: engine, draft: PointDraft(point), close: {}))
        editor.frame = CGRect(x: 0, y: 0, width: 440, height: 440)
        let window = NSWindow(contentRect: editor.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = editor
        editor.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let rep = editor.bitmapImageRepForCachingDisplay(in: editor.bounds)!
        editor.cacheDisplay(in: editor.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("point-editor.png"))
    }
}
