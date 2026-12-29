import Foundation

struct AppRelease: Decodable {
    struct Asset: Decodable {
        let name: String
        let state: String
    }

    let tag_name: String
    let assets: [Asset]

    enum Status: Equatable {
        case current, preparing, available(String)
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
        let dmg = "AutoClicker-\(version)-universal.dmg"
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
