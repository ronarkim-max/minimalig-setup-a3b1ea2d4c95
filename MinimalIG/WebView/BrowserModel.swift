import Foundation
import Combine
import WebKit
import UIKit

struct PresentedURL: Identifiable { let id = UUID(); let url: URL }

@MainActor
final class BrowserModel: ObservableObject {
    let webView: WKWebView
    @Published var notice: String?
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var externalPage: PresentedURL?
    @Published var downloadedFile: PresentedURL?
    private(set) var options: CleanerOptions
    private var observations: [NSKeyValueObservation] = []
    private(set) lazy var coordinator = WebViewCoordinator(owner: self)
    var finishedDownloads: [URL] = []

    init(options: CleanerOptions) {
        self.options = options
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true
        // Global .all would also break Story advancement and DM media.
        // Home-only suppression is handled by the cleaner, preserving user playback.
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        var setupFailed = false
        do { try ScriptInjector.install(into: configuration.userContentController, options: options) }
        catch { setupFailed = true }
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isInspectable = options.debugLogging
        observations = [
            webView.observe(\.isLoading, options: [.initial, .new]) { [weak self] view, _ in
                let loading = view.isLoading
                Task { @MainActor [weak self] in self?.isLoading = loading }
            },
            webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] view, _ in
                let back = view.canGoBack
                Task { @MainActor [weak self] in self?.canGoBack = back }
            }
        ]
        if setupFailed { notice = "UI 정리 파일을 읽지 못했습니다. 원본 Instagram을 표시합니다." }
        webView.load(URLRequest(url: NavigationPolicy.home))
    }

    func apply(_ options: CleanerOptions) {
        self.options = options
        webView.isInspectable = options.debugLogging
        do {
            try ScriptInjector.install(into: webView.configuration.userContentController, options: options)
            let encoded = try ScriptInjector.json(options)
            webView.evaluateJavaScript("window.MinimalIG?.updateSettings(\(encoded))", completionHandler: nil)
        } catch { notice = "설정을 적용하지 못했습니다. 앱을 다시 실행해 주세요." }
    }

    func openInSafari() {
        // Explicit browser fallback, not an authentication/token exchange.
        UIApplication.shared.open(NavigationPolicy.home)
    }

    func cleanFinishedDownloads() {
        for file in finishedDownloads { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        finishedDownloads.removeAll()
    }
}
