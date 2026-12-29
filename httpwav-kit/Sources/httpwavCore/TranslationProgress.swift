import Foundation

public nonisolated enum TranslationProgress {
    public static let projectURL = URL(string: "https://crowdin.com/project/yl33ly-music-player")!

    private static let badgeURL = URL(string: "https://badges.crowdin.net/yl33ly-music-player/localized.svg")!

    public static func load() async -> String? {
        let request = URLRequest(url: badgeURL, timeoutInterval: 20)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let percentage = percentage(inBadge: String(decoding: data, as: UTF8.self))
        else { return nil }
        return (Double(percentage) / 100).formatted(.percent)
    }

    static func percentage(inBadge badge: String) -> Int? {
        guard let match = badge.matches(of: />\s*(\d{1,3})%\s*</).last, let value = Int(match.1), value <= 100 else {
            return nil
        }
        return value
    }
}
