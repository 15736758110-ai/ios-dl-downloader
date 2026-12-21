import Foundation

// 后台 URLSession 工厂：固定 identifier，系统级后台续传。
// App 挂起或被杀后，会话由系统继续；再次启动用同一 identifier 重建即可接管在途任务。
enum SessionFactory {
    static let backgroundIdentifier = "com.longxiansheng.dldownloader.background"

    static func backgroundSession(delegate: URLSessionDelegate?, queue: OperationQueue?) -> URLSession {
        let cfg = URLSessionConfiguration.background(withIdentifier: backgroundIdentifier)
        cfg.timeoutIntervalForRequest = DownloadConfig.readTimeout
        cfg.timeoutIntervalForResource = TimeInterval(DownloadConfig.stallSeconds)
        cfg.httpMaximumConnectionsPerHost = DownloadConfig.laneCount
        // 不按需延后调度，尽快启动；等待网络恢复后自动重试。
        cfg.isDiscretionary = false
        cfg.sessionSendsLaunchEvents = true
        cfg.waitsForConnectivity = true
        return URLSession(configuration: cfg, delegate: delegate, delegateQueue: queue)
    }
}
