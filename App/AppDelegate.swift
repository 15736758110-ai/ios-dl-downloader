import UIKit
import SwiftUI

// App 生命周期代理：保存系统后台会话完成回调；切后台时申请一段缓冲时间。
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var shared: AppDelegate?

    // 系统在后台唤醒本 App 时传入的完成回调；后台会话事件全部处理完后必须调用，否则系统会判定异常挂起。
    static var backgroundCompletionHandler: (() -> Void)?

    private var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        AppDelegate.shared = self
        return true
    }

    // 系统为后台 URLSession 唤醒 App 时回调；保存 completionHandler，待事件处理完毕再触发。
    func application(_ application: UIApplication,
                     handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        AppDelegate.backgroundCompletionHandler = completionHandler
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        beginBackgroundTaskIfNeeded(application)
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        endBackgroundTaskIfNeeded()
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        endBackgroundTaskIfNeeded()
    }

    private func beginBackgroundTaskIfNeeded(_ application: UIApplication) {
        endBackgroundTaskIfNeeded()
        backgroundTaskId = application.beginBackgroundTask { [weak self] in
            self?.endBackgroundTaskIfNeeded()
        }
    }

    private func endBackgroundTaskIfNeeded() {
        if backgroundTaskId != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTaskId)
            backgroundTaskId = .invalid
        }
    }

    // 后台会话事件结束后由引擎调用。
    static func callBackgroundCompletionHandler() {
        let handler = backgroundCompletionHandler
        backgroundCompletionHandler = nil
        handler?()
    }
}
