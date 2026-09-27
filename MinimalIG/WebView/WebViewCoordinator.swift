import Foundation
import WebKit
import UIKit

@MainActor
final class WebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    weak var owner: BrowserModel?
    private var destinations: [ObjectIdentifier: URL] = [:]
    init(owner: BrowserModel) { self.owner = owner }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url, let owner else { decisionHandler(.cancel); return }
        // Subframes retain normal WebKit behavior; cleaner runs in main frame only.
        if action.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
        if NavigationPolicy.blocks(url, options: owner.options) {
            decisionHandler(.cancel)
            webView.load(URLRequest(url: NavigationPolicy.home))
            return
        }
        if NavigationPolicy.isInstagram(url) {
            decisionHandler(action.shouldPerformDownload ? .download : .allow)
        } else if url.scheme == "blob", action.shouldPerformDownload,
                  webView.url.map(NavigationPolicy.isInstagram) == true {
            decisionHandler(.download)
        } else {
            decisionHandler(.cancel)
            if ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
                if action.navigationType == .linkActivated || action.targetFrame == nil {
                    owner.externalPage = PresentedURL(url: url)
                } else {
                    owner.notice = "외부 인증/이동이 요청되었습니다. 필요하면 도구 메뉴에서 Safari로 Instagram을 여세요. Safari 로그인은 앱과 자동 공유되지 않습니다."
                }
            } else {
                owner.notice = "웹에서 사용할 수 없는 앱 전용 링크입니다. Instagram 웹의 뒤로 가기나 메뉴를 사용해 주세요."
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard action.targetFrame == nil, let url = action.request.url else { return nil }
        if NavigationPolicy.isInstagram(url) { webView.load(action.request) }
        else if ["https", "http"].contains(url.scheme ?? "") { owner?.externalPage = PresentedURL(url: url) }
        return nil
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let allowed = origin.protocol == "https" && ["www.instagram.com", "instagram.com"].contains(origin.host)
        decisionHandler(allowed ? .prompt : .deny)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showLoadError(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { showLoadError(error) }
    private func showLoadError(_ error: Error) {
        if (error as NSError).code != NSURLErrorCancelled {
            owner?.notice = "페이지를 불러오지 못했습니다. 연결을 확인하고 새로 고침하세요. 로그인이 제한되면 Safari에서 Instagram을 사용할 수 있습니다."
        }
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        owner?.notice = "웹 화면이 종료되었습니다. 새로 고침으로 다시 열어 주세요."
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MinimalIG-" + UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let filename = (suggestedFilename as NSString).lastPathComponent
            let url = folder.appendingPathComponent(filename.isEmpty || filename == "." || filename == ".." ? "download" : filename)
            destinations[ObjectIdentifier(download)] = url
            completionHandler(url)
        } catch { completionHandler(nil); owner?.notice = "다운로드 파일을 만들지 못했습니다." }
    }
    func downloadDidFinish(_ download: WKDownload) {
        if let url = destinations.removeValue(forKey: ObjectIdentifier(download)) {
            owner?.finishedDownloads.append(url)
            owner?.downloadedFile = PresentedURL(url: url)
        }
    }
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        if let url = destinations.removeValue(forKey: ObjectIdentifier(download)) {
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        owner?.notice = "다운로드에 실패했습니다. 웹에서 다시 시도해 주세요."
    }

    private func present(_ alert: UIAlertController, fallback: () -> Void) {
        guard let window = owner?.webView.window, var controller = window.rootViewController else { fallback(); return }
        while let next = controller.presentedViewController { controller = next }
        guard !(controller is UIAlertController) else { fallback(); return }
        controller.present(alert, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "Instagram", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in completionHandler() })
        present(alert, fallback: completionHandler)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "Instagram", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in completionHandler(true) })
        present(alert) { completionHandler(false) }
    }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: "Instagram", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "확인", style: .default) { [weak alert] _ in completionHandler(alert?.textFields?.first?.text) })
        present(alert) { completionHandler(nil) }
    }
}
