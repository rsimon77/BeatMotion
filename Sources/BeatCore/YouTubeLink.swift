import Foundation

public enum YouTubeLink {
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
