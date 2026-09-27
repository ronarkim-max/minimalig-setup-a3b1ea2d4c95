import SwiftUI
import SafariServices
import UIKit

struct ContentView: View {
    @ObservedObject var browser: BrowserModel
    @ObservedObject var settings: AppSettings
    @State private var showsSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { browser.webView.goBack() } label: {
                    Image(systemName: "chevron.left")
                }.accessibilityLabel("뒤로").disabled(!browser.canGoBack)
                if !settings.options.minimalMode || settings.options.showSearch {
                    Button { browser.navigate(.search) } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("계정 검색")
                        .padding(.leading, 12)
                }
                Spacer()
                Text("MinimalIG").font(.headline)
                Spacer()
                Menu {
                    Button("팔로잉 피드 열기") { browser.navigate(.following) }
                    Button("새로 고침") { browser.webView.reload() }
                    Button("Safari에서 Instagram 열기") { browser.openInSafari() }
                    Button("앱 설정", systemImage: "gearshape") { showsSettings = true }
                } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("설정 및 도구")
            }.padding(.horizontal, 18).frame(height: 44)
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
            Divider()
            HStack {
                tab("Home", icon: "house", destination: .home)
                tab("Messages", icon: "paperplane", destination: .messages)
                tab("Profile", icon: "person.crop.circle", destination: .profile)
            }.padding(.top, 9).padding(.bottom, 5)
        }
        .background(Color(uiColor: .systemBackground))
        .sheet(isPresented: $showsSettings) { SettingsView(settings: settings, browser: browser) }
        .sheet(item: $browser.externalPage) { page in SafariPage(url: page.url) }
        .sheet(item: $browser.downloadedFile, onDismiss: { browser.cleanFinishedDownloads() }) { file in
            SharePage(url: file.url)
        }
        .onChange(of: settings.options) { _, options in browser.apply(options) }
    }

    private func tab(_ title: String, icon: String, destination: BrowserDestination) -> some View {
        Button { browser.navigate(destination) } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 20))
                Text(title).font(.caption2)
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title)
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
