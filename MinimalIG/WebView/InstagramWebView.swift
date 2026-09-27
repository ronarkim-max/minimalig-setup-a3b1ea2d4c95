import SwiftUI
import WebKit

struct InstagramWebView: UIViewRepresentable {
    @ObservedObject var browser: BrowserModel
    func makeUIView(context: Context) -> WKWebView { browser.webView }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
