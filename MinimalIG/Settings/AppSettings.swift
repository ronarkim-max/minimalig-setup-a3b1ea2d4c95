import Foundation
import Combine

struct CleanerOptions: Codable, Equatable {
    var minimalMode = true
    var hideReels = true
    var hideExplore = true
    var hideSuggestedPosts = true
    var hideSuggestedAccounts = true
    var blockReelsRoutes = true
    var blockExploreRoutes = true
    var hideHomeFeed = false
    // Stories protection is an invariant, including in Focus Mode.
    var keepStories = true
    var disableVideoAutoplay = true
    var showSearch = true
    var showNotifications = true
    var showCreate = false
    var debugLogging = false
}

@MainActor
final class AppSettings: ObservableObject {
    @Published var options: CleanerOptions {
        didSet {
            if let data = try? JSONEncoder().encode(options) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }
    private static let key = "MinimalIG.cleanerOptions.v1"
    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(CleanerOptions.self, from: data) {
            options = saved
        } else { options = CleanerOptions() }
        // The 1.2 interface has no Focus switch. Restore the feed once on upgrade.
        let migrationKey = "MinimalIG.nativeNavigation.v1"
        if !UserDefaults.standard.bool(forKey: migrationKey) {
            options.hideHomeFeed = false
            if let data = try? JSONEncoder().encode(options) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
            UserDefaults.standard.set(true, forKey: migrationKey)
        }
    }
}
