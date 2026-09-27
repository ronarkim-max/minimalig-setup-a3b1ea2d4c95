import SwiftUI
import SafariServices
import UIKit

struct ContentView: View {
    @ObservedObject var browser: BrowserModel
    @ObservedObject var settings: AppSettings

    var body: some View {
        VStack(spacing: 0) {
            if browser.isLoading { ProgressView().progressViewStyle(.linear) }
            if let notice = browser.notice {
                HStack(alignment: .top) {
                    Text(notice).font(.caption).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { browser.notice = nil } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("안내 닫기")
                }.padding(12).background(Color.secondary.opacity(0.12))
            }
            InstagramWebView(browser: browser)

        }
        .background(Color(uiColor: .systemBackground))
        .sheet(item: $browser.externalPage) { page in SafariPage(url: page.url) }
        .sheet(item: $browser.downloadedFile, onDismiss: { browser.cleanFinishedDownloads() }) { file in
            SharePage(url: file.url)
        }
        .onChange(of: settings.options) { _, options in browser.apply(options) }
    }

}

struct SafariPage: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct SharePage: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
