import Foundation
import Combine
import WebKit
import UIKit

enum BrowserDestination: String { case home, messages, profile, following, search }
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

    func navigate(_ destination: BrowserDestination) {
        notice = nil
        let command = "window.MinimalIG?.navigate('\(destination.rawValue)') ?? false"
        webView.evaluateJavaScript(command) { [weak self] value, _ in
            guard let self, (value as? Bool) != true else { return }
            switch destination {
            case .home: self.webView.load(URLRequest(url: NavigationPolicy.home))
            case .messages:
                self.webView.load(URLRequest(url: URL(string: "https://www.instagram.com/direct/inbox/")!))
            case .profile:
                self.notice = "내 프로필 링크를 찾지 못했습니다. Instagram 웹의 프로필 메뉴를 사용해 주세요."
            case .following:
                self.notice = "공식 팔로잉 링크를 찾지 못했습니다. Instagram 상단 메뉴에서 Following/팔로잉을 선택해 주세요. 이 계정의 웹 UI에서 지원하지 않을 수 있습니다."
            case .search:
                self.notice = "검색 메뉴를 찾지 못했습니다. Instagram 웹의 검색 버튼을 사용해 주세요. 계정 검색 결과와 팔로우 기능은 숨기지 않습니다."
            }
        }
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
