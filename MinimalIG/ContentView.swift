import SwiftUI
import SafariServices
import UIKit

struct ContentView: View {
    @ObservedObject var browser: BrowserModel
    @ObservedObject var settings: AppSettings
    @State private var profileUsername = ""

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
            Divider()
            HStack {
                tab("홈", icon: "house", destination: .home)
                tab("탐색", icon: "magnifyingglass", destination: .explore)
                tab("DM", icon: "paperplane", destination: .messages)
                tab("프로필", icon: "person.crop.circle", destination: .profile)
            }.padding(.top, 9).padding(.bottom, 5)

        }
        .background(Color(uiColor: .systemBackground))
        .sheet(item: $browser.externalPage) { page in SafariPage(url: page.url) }
        .sheet(item: $browser.downloadedFile, onDismiss: { browser.cleanFinishedDownloads() }) { file in
            SharePage(url: file.url)
        }
        .alert("내 프로필 열기", isPresented: $browser.needsProfileUsername) {
            TextField("Instagram 사용자 이름", text: $profileUsername)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("열기") { browser.openProfile(username: profileUsername) }
            Button("취소", role: .cancel) { }
        } message: {
            Text("Instagram이 내 프로필 메뉴를 제공하지 않았습니다. 사용자 이름을 입력하면 해당 프로필을 엽니다. 비밀번호는 필요하지 않습니다.")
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
