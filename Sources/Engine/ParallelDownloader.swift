import Foundation
import CryptoKit

// 单任务下载结果。
enum DownloadResult {
    case completed(localPath: String, size: Int64, sha: String)
    case paused
    case failed(String)
}

// 单路分片上下文。delegate 回调在串行 delegateQueue 内执行，字段无需额外加锁。
private struct LaneContext {
    let index: Int
    let start: Int64
    let end: Int64
    var written: Int64
    var fileHandle: FileHandle?
    var task: URLSessionDataTask?
    var readErr: Error?
    var cancelled: Bool
}

// 分片并发下载执行器：一个任务跑一次。支持 Range 时分片多路，否则单连接串行兜底；
// 断点续传按 .part.meta 各路偏移继续；完成后校验大小并回算 SHA-256。
final class ParallelDownloader: NSObject, URLSessionDataDelegate {
    private var session: URLSession!
    private let throttle: ThrottleBucket
    private let shouldStop: () -> Bool
    private let onProgress: (Int64, Int64) -> Void
    private let completion: (DownloadResult) -> Void

    private var lanes: [LaneContext] = []
    private var group = DispatchGroup()
    private var total: Int64 = 0
    private var partURL: URL!
    private var destinationURL: URL!
    private var downloadURL: URL!
    private var task: DownloadTask!
    private var finished = false
    // 进度上报节流：距上次上报不足间隔只累积字节，避免每块数据都回调压垮主线程。
    private var lastReportTs: TimeInterval = 0
    private static let reportInterval: TimeInterval = 0.3

    init(throttle: ThrottleBucket,
         shouldStop: @escaping () -> Bool = { false },
         onProgress: @escaping (Int64, Int64) -> Void = { _, _ in },
         completion: @escaping (DownloadResult) -> Void) {
        self.throttle = throttle
        self.shouldStop = shouldStop
        self.onProgress = onProgress
        self.completion = completion
    }

    // 会话由管理器构造（构造时绑定本执行器为 delegate）后挂接；URLSession.delegate 不可事后赋值。
    func attach(session: URLSession) {
        self.session = session
    }

    func execute(task: DownloadTask, partURL: URL) {
        self.task = task
        self.partURL = partURL
        self.destinationURL = AppDirectories.downloads.appendingPathComponent(task.name)
        guard let url = URL(string: task.url) else {
            finish(.failed(LS.errInvalidUrl))
            return
        }
        self.downloadURL = url

        Probe.probe(url: url) { [weak self] result in
            guard let self = self else { return }
            guard let result = result, result.total > 0 else {
                self.finish(.failed(LS.errProbeFail))
                return
            }
            self.total = result.total
            self.beginDownload(supportsRange: result.supportsRange)
        }
    }

    private func beginDownload(supportsRange: Bool) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: partURL.path) {
            fm.createFile(atPath: partURL.path, contents: Data())
        }

        let configured = DownloadConfig.laneCount
        let useParallel = supportsRange && configured > 1
        let laneCount = useParallel ? configured : 1

        var initial = MetaStore.load(partURL: partURL, total: total, lanes: configured) ?? [Int64](repeating: 0, count: configured)
        if initial.count != configured { initial = [Int64](repeating: 0, count: configured) }

        let seg = total / Int64(laneCount)

        for i in 0..<laneCount {
            let lo = Int64(i) * seg
            let hi = (i == laneCount - 1) ? total - 1 : (Int64(i) + 1) * seg - 1
            let written = min(initial[i], max(0, hi - lo + 1))
            var lane = LaneContext(index: i, start: lo, end: hi, written: written,
                                   fileHandle: nil, task: nil, readErr: nil, cancelled: false)
            lanesSetupFileHandle(&lane)
            lanes.append(lane)
        }

        if useParallel {
            startParallel()
        } else {
            startSerial()
        }

        group.notify(queue: DispatchQueue.global()) { [weak self] in
            self?.joinFinished()
        }
    }

    private func lanesSetupFileHandle(_ lane: inout LaneContext) {
        guard let fh = try? FileHandle(forWritingTo: partURL) else { return }
        fh.seek(toFileOffset: UInt64(lane.start + lane.written))
        lane.fileHandle = fh
    }

    private func startParallel() {
        for i in lanes.indices {
            group.enter()
            var lane = lanes[i]
            let range = "bytes=\(lane.start + lane.written)-\(lane.end)"
            var req = URLRequest(url: downloadURL)
            req.httpMethod = "GET"
            req.setValue(range, forHTTPHeaderField: "Range")
            req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
            req.timeoutInterval = DownloadConfig.readTimeout
            let dataTask = session.dataTask(with: req)
            dataTask.taskDescription = String(i)
            lane.task = dataTask
            lanes[i] = lane
            dataTask.resume()
        }
    }

    private func startSerial() {
        group.enter()
        var lane = lanes[0]
        let have = lane.written
        let range = "bytes=\(have)-"
        var req = URLRequest(url: downloadURL)
        req.httpMethod = "GET"
        req.setValue(range, forHTTPHeaderField: "Range")
        req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        req.timeoutInterval = DownloadConfig.readTimeout
        let dataTask = session.dataTask(with: req)
        dataTask.taskDescription = "0"
        lane.task = dataTask
        lanes[0] = lane
        dataTask.resume()
    }

    // MARK: - URLSessionDataDelegate

    private func laneIndex(for task: URLSessionTask) -> Int? {
        guard let desc = task.taskDescription, let id = Int(desc) else { return nil }
        guard id >= 0 && id < lanes.count else { return nil }
        return id
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let laneIndex = laneIndex(for: dataTask) else { return }
        if shouldStop() {
            lanes[laneIndex].cancelled = true
            dataTask.cancel()
            return
        }
        throttle.consume(data.count)
        if let fh = lanes[laneIndex].fileHandle {
            fh.seek(toFileOffset: UInt64(lanes[laneIndex].start + lanes[laneIndex].written))
            fh.write(data)
        }
        lanes[laneIndex].written += Int64(data.count)
        let now = Date().timeIntervalSince1970
        let done = lanesTotalWritten()
        if now - lastReportTs >= Self.reportInterval {
            lastReportTs = now
            onProgress(done, total)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let laneIndex = laneIndex(for: task) else { return }
        if let error = error {
            let isCancelled = (error as? URLError)?.code == .cancelled
            if !isCancelled {
                lanes[laneIndex].readErr = error
            }
        }
        lanes[laneIndex].fileHandle?.closeFile()
        lanes[laneIndex].fileHandle = nil
        group.leave()
    }

    // 后台会话全部事件处理完毕后回调，供 App 通知系统可挂起。
    var onBackgroundEventsFinished: (() -> Void)?

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        onBackgroundEventsFinished?()
    }

    // MARK: - 收尾

    private func lanesTotalWritten() -> Int64 {
        lanes.reduce(Int64(0)) { $0 + $1.written }
    }

    private func joinFinished() {
        guard !finished else { return }
        finished = true
        onProgress(lanesTotalWritten(), total)

        let hadError = lanes.contains { $0.readErr != nil }
        let wasPaused = lanes.contains { $0.cancelled }

        for lane in lanes {
            lane.fileHandle?.closeFile()
        }

        if wasPaused && !hadError {
            MetaStore.save(partURL: partURL, total: total, laneWritten: lanes.map { $0.written })
            finish(.paused)
            return
        }
        if hadError {
            MetaStore.save(partURL: partURL, total: total, laneWritten: lanes.map { $0.written })
            let reason = lanes.first(where: { $0.readErr != nil })?.readErr?.localizedDescription ?? LS.errNetwork
            finish(.failed(reason))
            return
        }

        let size = AppDirectories.fileSize(of: partURL)
        if size != total {
            finish(.failed(LS.errSizeMismatch))
            return
        }

        let sha = computeSHA256(partURL: partURL)
        do {
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.moveItem(at: partURL, to: destinationURL)
            MetaStore.remove(partURL: partURL)
            finish(.completed(localPath: destinationURL.path, size: size, sha: sha))
        } catch {
            finish(.failed(LS.errOpenFail))
        }
    }

    private func computeSHA256(partURL: URL) -> String {
        guard let fh = try? FileHandle(forReadingFrom: partURL) else { return "" }
        defer { fh.closeFile() }
        var hasher = SHA256()
        while let data = try? fh.read(upToCount: DownloadConfig.hashBufferSize), !data.isEmpty {
            hasher.update(data: data)
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func finish(_ result: DownloadResult) {
        for lane in lanes { lane.task?.cancel() }
        completion(result)
    }
}
