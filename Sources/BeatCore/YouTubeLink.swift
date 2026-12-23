import Foundation

public enum YouTubeLink {
    /// A linkben megadott kezdet mp-ben: `t=98`, `t=1m38s` vagy `start=98`.
    public static func start(from text: String) -> Double? {
        guard videoID(from: text) != nil else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let items = URLComponents(string: trimmed.contains("://") ? trimmed : "https://" + trimmed)?.queryItems ?? []
        guard let value = items.first(where: { $0.name == "t" || $0.name == "start" })?.value,
              let match = value.wholeMatch(of: /(?:(\d{1,2})h)?(?:(\d{1,4})m)?(?:(\d{1,6})s?)?/) else { return nil }
        func number(_ part: Substring?) -> Double { part.flatMap { Double($0) } ?? 0 }
        let seconds = number(match.1) * 3600 + number(match.2) * 60 + number(match.3)
        return seconds > 0 ? seconds : nil
    }

    public static func videoID(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let parts = URLComponents(string: full), let host = parts.host?.lowercased() else { return nil }
        let path = parts.path.split(separator: "/").map(String.init)
        var id: String?
        if host == "youtu.be" || host == "www.youtu.be" {
            id = path.first
        } else if ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "www.youtube-nocookie.com"].contains(host) {
            if path.first == "watch" {
                id = parts.queryItems?.first { $0.name == "v" }?.value
            } else if path.count >= 2, ["shorts", "embed", "live", "v"].contains(path[0]) {
                id = path[1]
            }
        }
        guard let id, id.wholeMatch(of: /[A-Za-z0-9_-]{11}/) != nil else { return nil }
        return id
    }
}
