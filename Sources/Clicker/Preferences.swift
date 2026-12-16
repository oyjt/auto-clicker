import AppKit
import SwiftUI
import ClickerCore

enum AppearanceMode: String, CaseIterable { case system, light, dark }
enum AppLanguage: String, CaseIterable { case system, zh, en }

extension ClickEngine {
    var isEnglish: Bool {
        language == .en || (language == .system && !(Locale.preferredLanguages.first ?? "en").hasPrefix("zh"))
    }
    func t(_ chinese: String, _ english: String) -> String { isEnglish ? english : chinese }
    var appName: String { t("自动点击器", "Auto Clicker") }
    func kindName(_ kind: ClickKind) -> String {
        switch kind {
        case .left: return t("左键单击", "Left click")
        case .right: return t("右键单击", "Right click")
        case .double: return t("左键双击", "Double click")
        }
    }
    func applyAppearance() {
        NSApp.appearance = appearance == .system ? nil : NSAppearance(named: appearance == .dark ? .darkAqua : .aqua)
        overlays?.refresh()
    }
}

struct Shortcut: Equatable {
    // ANSI hardware order. The ISO section key at 0x0A is omitted.
    static let keys = Array("ASDFHGZXCVBQWERYT123465=97-80]OU[IP").map(String.init) + ["Return","L","J","'","K",";","\\",",","/","N","M",".","Tab","Space"]
    static let modifiers = ["⌃⌥", "⌃⇧", "⌥⇧", "⌥⌘", "⌃⌘", "⌃⌥⌘"]
    static let run = Shortcut(modifier: "⌃⌥", key: "Space")
    static let capture = Shortcut(modifier: "⌃⌥", key: "A")
    var modifier: String
    var key: String
    var value: String { modifier + " " + key }
    static func load(_ value: String?) -> Shortcut? {
        guard let parts = value?.components(separatedBy: " "), parts.count == 2,
              modifiers.contains(parts[0]), keys.contains(parts[1]) else { return nil }
        return Shortcut(modifier: parts[0], key: parts[1])
    }
}

extension Shortcut {
    // ANSI key codes skip the ISO-only section key at 0x0A.
    private static let keyCodes = keys.indices.map { $0 < 10 ? $0 : $0 + 1 }
    var keyCode: Int? { Self.keys.firstIndex(of: key).map { Self.keyCodes[$0] } }

    static func recorded(code: Int, flags: NSEvent.ModifierFlags) -> Shortcut? {
        guard let index = keyCodes.firstIndex(of: code) else { return nil }
        var modifier = ""
        if flags.contains(.control) { modifier += "⌃" }
        if flags.contains(.option) { modifier += "⌥" }
        if flags.contains(.shift) { modifier += "⇧" }
        if flags.contains(.command) { modifier += "⌘" }
        guard modifiers.contains(modifier) else { return nil }
        return Shortcut(modifier: modifier, key: keys[index])
    }
}
