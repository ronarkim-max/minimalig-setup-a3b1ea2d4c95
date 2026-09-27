import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var browser: BrowserModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Minimal Mode", isOn: $settings.options.minimalMode)
                } footer: { Text("OFF로 바꾸면 앱이 숨긴 요소와 경로 차단이 해제됩니다.") }
                Section("Minimal Mode") {
                    Toggle("Hide Reels", isOn: $settings.options.hideReels)
                    Toggle("Hide Explore", isOn: $settings.options.hideExplore)
                    Toggle("Hide Suggested Posts", isOn: $settings.options.hideSuggestedPosts)
                    Toggle("Hide Suggested Accounts", isOn: $settings.options.hideSuggestedAccounts)
                    Toggle("Block Reels Routes", isOn: $settings.options.blockReelsRoutes)
                    Toggle("Block Explore Routes", isOn: $settings.options.blockExploreRoutes)
                }.disabled(!settings.options.minimalMode)
                Section {
                    Toggle("Hide Home Feed · Focus Mode", isOn: $settings.options.hideHomeFeed)
                    Toggle("Keep Stories", isOn: .constant(true)).disabled(true)
                    Toggle("Disable Video Autoplay", isOn: $settings.options.disableVideoAutoplay)
                } header: { Text("Home") } footer: {
                    Text("Stories 보호는 항상 ON입니다. Stories를 식별할 수 없으면 피드를 숨기지 않습니다. 자동재생 차단은 Home 게시물에만 적용하며, Story와 DM은 원본 동작을 유지합니다.")
                }.disabled(!settings.options.minimalMode)
                Section("Instagram Navigation") {
                    Toggle("Show Search", isOn: $settings.options.showSearch)
                    Toggle("Show Notifications", isOn: $settings.options.showNotifications)
                    Toggle("Show Create", isOn: $settings.options.showCreate)
                }.disabled(!settings.options.minimalMode)
                Section {
                    Toggle("Debug Logging", isOn: $settings.options.debugLogging)
                    Text("콘솔에는 정리 상태와 경로 종류만 기록합니다. 계정명, URL, 메시지, 쿠키는 기록하지 않습니다.").font(.caption)
                } header: { Text("Debug") }
                Section("로그인 및 알림") {
                    Text("로그인은 Instagram 웹에서만 진행합니다. Safari에서 로그인해도 이 앱으로 세션이 자동 전달되지 않습니다.")
                    Button("Safari에서 Instagram 사용") { browser.openInSafari() }
                    Text("Instagram native push notification과 동일한 DM 알림은 현재 wrapper 구조만으로 보장할 수 없음").font(.caption)
                }
            }.navigationTitle("설정")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
        }
    }
}
