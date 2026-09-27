import XCTest
@testable import MinimalIG

final class NavigationPolicyTests: XCTestCase {
    func testDiscoveryBlockedButSearchAndSharedPostsAllowed() {
        let options = CleanerOptions()
        for path in ["/reels", "/reels/", "/reels/abc/", "/explore/tags/example/"] {
            XCTAssertTrue(NavigationPolicy.blocks(URL(string: "https://www.instagram.com" + path)!, options: options))
        }
        for path in ["/", "/explore/", "/explore/search/", "/search/", "/direct/inbox/", "/stories/friend/1/", "/reel/shared/", "/reelsomething/"] {
            XCTAssertFalse(NavigationPolicy.blocks(URL(string: "https://www.instagram.com" + path)!, options: options))
        }
    }
    func testOriginValidation() {
        for raw in ["https://www.instagram.com/", "https://instagram.com/", "https://accountscenter.instagram.com/"] {
            XCTAssertTrue(NavigationPolicy.isInstagram(URL(string: raw)!))
        }
        for raw in ["https://instagram.com.example.org/", "http://instagram.com/", "https://evilinstagram.com/", "https://www.instagram.com:444/", "https://l.instagram.com/"] {
            XCTAssertFalse(NavigationPolicy.isInstagram(URL(string: raw)!))
        }
    }
    func testMinimalModeAndRouteToggles() {
        let reels = URL(string: "https://www.instagram.com/reels/")!
        var options = CleanerOptions()
        options.minimalMode = false
        XCTAssertFalse(NavigationPolicy.blocks(reels, options: options))
        options.minimalMode = true
        options.blockReelsRoutes = false
        XCTAssertFalse(NavigationPolicy.blocks(reels, options: options))
    }
    func testSettingsRoundTripAndDefaults() throws {
        let options = CleanerOptions()
        XCTAssertEqual(try JSONDecoder().decode(CleanerOptions.self, from: JSONEncoder().encode(options)), options)
        XCTAssertTrue(options.keepStories)
        XCTAssertTrue(options.showSearch)
        XCTAssertFalse(options.debugLogging)
        XCTAssertFalse(options.hideHomeFeed)
    }
}
