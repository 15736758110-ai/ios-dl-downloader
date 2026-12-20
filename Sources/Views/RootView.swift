import SwiftUI

// 根视图：手机端本机下载主页，单页纵向滚动，分区排列。
struct RootView: View {
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    AddLinkSection()
                    RateLimitSection()
                    TaskSection()
                    FileSection()
                    InfoSection()
                }
                .padding(14)
            }
            .navigationTitle(localization.t("appTitle"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { localization.toggle() }) {
                        Text(localization.language.displayName)
                            .font(.caption)
                            .padding(6)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(6)
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
