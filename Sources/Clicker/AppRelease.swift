import Foundation
import Combine

struct AppRelease: Decodable {
    struct Asset: Decodable {
        let name: String
        let state: String
    }

    let tag_name: String
    let assets: [Asset]

    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    static let releases = URL(string: "https://github.com/oyjt/auto-clicker/releases")!

    static func installer(_ version: String) -> String {
        "AutoClicker-\(version)-universal.dmg"
    }

    enum Status: Equatable {
        case idle, checking, current, preparing, available(String), failed

        func spinsIcon(reduceMotion: Bool) -> Bool {
            self == .checking && !reduceMotion
        }

        var downloadURL: URL? {
            guard case .available(let version) = self else { return nil }
            return releases.appending(path: "download/v\(version)/\(installer(version))")
        }
    }

    func status(current: String) throws -> Status {
        func parts(_ version: String) throws -> [Int] {
            let fields = version.split(separator: ".", omittingEmptySubsequences: false)
            guard fields.count == 3 else { throw URLError(.cannotParseResponse) }
            return try fields.map {
                guard let number = Int($0), number >= 0, String(number) == $0 else {
                    throw URLError(.cannotParseResponse)
                }
                return number
            }
        }
        guard tag_name.first == "v" else { throw URLError(.cannotParseResponse) }
        let version = String(tag_name.dropFirst())
        guard try parts(current).lexicographicallyPrecedes(parts(version)) else { return .current }
        let dmg = Self.installer(version)
        return assets.contains { $0.name == dmg && $0.state == "uploaded" } ? .available(version) : .preparing
    }

    static func check(current: String) async throws -> Status {
        let url = URL(string: "https://api.github.com/repos/oyjt/auto-clicker/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Self.self, from: data).status(current: current)
    }
}

@MainActor
final class UpdateCheck: ObservableObject {
    @Published private(set) var status: AppRelease.Status
    private(set) var startedAt = Date()
    private var lastCheck: Date?
    let version: String

    init(version: String = AppRelease.current ?? "—", status: AppRelease.Status = .idle) {
        self.version = version
        self.status = status
    }

    func check(manual: Bool, fetch: (String) async throws -> AppRelease.Status = AppRelease.check) async {
        guard status != .checking else { return }
        if !manual, let lastCheck, Date().timeIntervalSince(lastCheck) < 300 { return }
        startedAt = Date()
        status = .checking
        do {
            let result = try await fetch(version)
            status = !manual && result == .current ? .idle : result
            lastCheck = Date()
        } catch {
            lastCheck = nil
            status = manual ? .failed : .idle
        }
    }
}

struct Upgrade: Identifiable {
    let id: String
    let previous: String?
    let sections: [(version: String, changes: [String])]

    static func onLaunch(current: String, hadSavedPlan: Bool, english: Bool,
                         defaults: UserDefaults = .standard,
                         changelog: URL? = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")) -> Upgrade? {
        let key = "lastLaunchedVersion"
        let previous = defaults.string(forKey: key)
        if let previous, current.compare(previous, options: .numeric) != .orderedDescending { return nil }
        // v1.10.1 was the last release without a launch version record.
        if previous == nil && (!hadSavedPlan || current.compare("1.10.1", options: .numeric) != .orderedDescending) {
            defaults.set(current, forKey: key)
            return nil
        }
        guard let url = changelog,
              let notes = try? String(contentsOf: url, encoding: .utf8),
              let upgrade = Upgrade(current: current, previous: previous, english: english, notes: notes) else { return nil }
        defaults.set(current, forKey: key)
        return upgrade
    }

    init?(current: String, previous: String?, english: Bool, notes: String) {
        id = current
        self.previous = previous
        let heading = english ? "### Changes" : "### 改进"
        var groups: [(String, [String])] = []
        guard let start = notes.range(of: "\n## [\(current)]") else { return nil }
        for section in notes[start.lowerBound...].components(separatedBy: "\n## [").dropFirst() {
            let version = String(section.prefix { $0 != "]" })
            if let previous {
                if version.compare(previous, options: .numeric) != .orderedDescending { break }
            } else if version != current { break }
            let lines = section.components(separatedBy: "\n").drop(while: { $0 != heading }).dropFirst()
            let changes = lines.prefix { !$0.hasPrefix("### ") }.filter { $0.hasPrefix("- ") }.map { String($0.dropFirst(2)) }
            guard !changes.isEmpty else { return nil }
            groups.append((version, changes))
        }
        guard !groups.isEmpty else { return nil }
        sections = groups
    }
}
