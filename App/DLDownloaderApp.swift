import SwiftUI

// 下载器 App 入口：挂载语言状态与下载管理器，引擎层静态文案在启动时绑定。
@main
struct DLDownloaderApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var localization = LocalizationStore()
    @StateObject private var manager = DownloadManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(localization)
                .environmentObject(manager)
                .id(localization.language.rawValue)
                .onAppear {
                    LS.translate = { [localization] key in
                        localization.t(key)
                    }
                }
        }
    }
}
