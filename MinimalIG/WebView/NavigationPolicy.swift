import Foundation

enum NavigationPolicy {
    static let home = URL(string: "https://www.instagram.com/")!

    static func isInstagram(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(),
              url.port == nil || url.port == 443 else { return false }
        return host == "instagram.com" || host == "www.instagram.com" || host == "accountscenter.instagram.com"
    }

    static func blocks(_ url: URL, options: CleanerOptions) -> Bool {
        guard options.minimalMode, isInstagram(url) else { return false }
        let path = url.path.lowercased()
        func matches(_ route: String) -> Bool { path == route || path.hasPrefix(route + "/") }
        if path == "/explore" || path == "/explore/" || matches("/explore/search") || matches("/search") { return false }
        // /reel/<id> is deliberately retained: it can be a post shared through DM/profile.
        return (options.blockReelsRoutes && matches("/reels")) ||
            (options.blockExploreRoutes && matches("/explore"))
    }
}
