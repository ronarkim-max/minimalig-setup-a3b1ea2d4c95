import SwiftUI

@main
@MainActor
struct MinimalIGApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var browser: BrowserModel
    init() {
        let settings = AppSettings()
        _settings = StateObject(wrappedValue: settings)
        _browser = StateObject(wrappedValue: BrowserModel(options: settings.options))
    }
    var body: some Scene {
        WindowGroup { ContentView(browser: browser, settings: settings) }
    }
}
