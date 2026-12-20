import Foundation

// 探测源站：取整包总大小，并判断是否支持 Range 分片（206）。
// 对应 PS4 端 probe_remote：先 HEAD，HEAD miss 补一次 GET 取头即断；
// 跟随 301/302 跳转；禁 gzip，避免 Content-Length 取成压缩后长度。
struct ProbeResult {
    let total: Int64
    let supportsRange: Bool
}

enum Probe {
    private static var session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = DownloadConfig.connectTimeout
        cfg.httpMaximumConnectionsPerHost = DownloadConfig.laneCount
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    static func probe(url: URL, completion: @escaping (ProbeResult?) -> Void) {
        head(url: url) { total in
            if let total = total, total > 0 {
                rangeCheck(url: url) { supports in
                    completion(ProbeResult(total: total, supportsRange: supports))
                }
                return
            }
            getContentLength(url: url) { total in
                guard let total = total, total > 0 else {
                    completion(nil)
                    return
                }
                rangeCheck(url: url) { supports in
                    completion(ProbeResult(total: total, supportsRange: supports))
                }
            }
        }
    }

    // HEAD 取 Content-Length；响应头到达即取消，不拉 body。
    private static func head(url: URL, completion: @escaping (Int64?) -> Void) {
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        req.timeoutInterval = DownloadConfig.connectTimeout
        let task = session.dataTask(with: req) { _, response, _ in
            completion(contentLength(from: response))
        }
        task.resume()
    }

    // HEAD 被挡（短链/CDN 常见 404）时补一次 GET，读完头即断开。
    private static func getContentLength(url: URL, completion: @escaping (Int64?) -> Void) {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        req.timeoutInterval = DownloadConfig.connectTimeout
        let task = session.dataTask(with: req) { _, response, _ in
            completion(contentLength(from: response))
        }
        task.resume()
    }

    // Range 请求首字节，响应 206 即支持分片；200 或其他视为不支持。
    private static func rangeCheck(url: URL, completion: @escaping (Bool) -> Void) {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        req.timeoutInterval = DownloadConfig.connectTimeout
        let task = session.dataTask(with: req) { _, response, _ in
            guard let http = response as? HTTPURLResponse else {
                completion(false)
                return
            }
            completion(http.statusCode == 206)
        }
        task.resume()
    }

    private static func contentLength(from response: URLResponse?) -> Int64? {
        guard let http = response as? HTTPURLResponse else { return nil }
        if let cl = http.value(forHTTPHeaderField: "Content-Length"), let v = Int64(cl), v > 0 {
            return v
        }
        let expected = http.expectedContentLength
        return expected > 0 ? expected : nil
    }
}
