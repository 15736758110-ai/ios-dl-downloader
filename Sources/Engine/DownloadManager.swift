import Foundation
import Combine

// 下载管理器：串行调度（一次一个文件）、任务持久化、分片续传、限速、
// 完成后 SHA-256 回填、本机文件列表与重命名/删除/分享。
// 对应 PS4 端 store + download + worker 的组合，手机端不依赖 PS4 后端。
final class DownloadManager: ObservableObject {
    @Published var tasks: [DownloadTask] = []
    // 实时速率（运行时采样，不落盘；键为任务 id）。
    @Published var speeds: [UUID: Int64] = [:]
    // 输入侧错误提示（链接为空/格式不合法时内联展示，不落盘）。
    @Published var inputError: String = ""

    private let queue = DispatchQueue(label: "dl.manager")
    private let store = JsonStore<DownloadTask>(fileName: "dl_tasks")
    private let throttle = ThrottleBucket()
    private var runningId: UUID?
    private var pauseRequested = Set<UUID>()
    private var executors = [UUID: ParallelDownloader]()
    private var rateBps: Int64 = 0
    private var lastSample: [UUID: (done: Int64, ts: TimeInterval)] = [:]

    init() {
        tasks = store.load().map { $0.sanitized() }
        // 启动恢复：未完成任务置暂停，不自动入队下载，等用户手动继续。
        for i in tasks.indices {
            if tasks[i].state.isActive && tasks[i].state != .paused {
                tasks[i].state = .paused
            }
        }
        persist()
    }

    // MARK: - 任务增删

    // 加入下载链接；同 url 已有活跃任务时跳过；文件名非法字符清洗。返回是否成功入队。
    @discardableResult
    func enqueue(url rawUrl: String, name rawName: String) -> Bool {
        let url = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else {
            inputError = LS.errEmptyUrl
            return false
        }
        guard let parsed = URL(string: url), isValidHTTPURL(parsed) else {
            inputError = LS.errInvalidUrl
            return false
        }
        if tasks.contains(where: { $0.state.isActive && $0.url == url }) {
            return false
        }
        let safeName = safeFileName(rawName, fallback: parsed.lastPathComponent)
        let task = DownloadTask(
            url: url,
            name: safeName,
            state: .queued
        )
        tasks.insert(task, at: 0)
        persist()
        inputError = ""
        schedule()
        return true
    }

    func pause(id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        pauseRequested.insert(id)
        if tasks[index].state == .downloading || tasks[index].state == .queued {
            tasks[index].state = .paused
        }
        persist()
        notify()
    }

    func resume(id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        pauseRequested.remove(id)
        tasks[index].state = .queued
        tasks[index].err = ""
        persist()
        schedule()
    }

    func retry(id: UUID) {
        resume(id: id)
    }

    // 删除任务记录并删除本机成品、分片与 meta。进行中的任务不允许删。
    func removeTaskAndFile(id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let task = tasks[index]
        guard task.state.canDelete else { return }
        if !task.localPath.isEmpty {
            AppDirectories.removeFile(at: URL(fileURLWithPath: task.localPath))
        }
        let partFile = partFileURL(for: task)
        MetaStore.remove(partURL: partFile)
        tasks.remove(at: index)
        persist()
        notify()
    }

    // 清空已结束任务（完成/失败/取消）；无确认弹窗。
    func clearFinished() {
        tasks.removeAll { !$0.state.isActive }
        persist()
        notify()
    }

    // MARK: - 限速

    func setRateLimit(_ bps: Int64) {
        rateBps = max(0, bps)
        throttle.setRate(rateBps)
    }

    func currentRateLimit() -> Int64 { rateBps }

    // MARK: - 调度

    private func schedule() {
        queue.async { [weak self] in
            guard let self = self else { return }
            guard self.runningId == nil else { return }
            guard let next = self.tasks.first(where: { $0.state == .queued }) else { return }
            self.startTask(next)
        }
    }

    private func startTask(_ task: DownloadTask) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            self.runningId = task.id
            self.update(id: task.id) { $0.state = .downloading; $0.startTs = Int64(Date().timeIntervalSince1970); $0.err = "" }
            self.notify()

            let partFile = partFileURL(for: task)
            let executor = ParallelDownloader(
                throttle: self.throttle,
                shouldStop: { self.pauseRequested.contains(task.id) },
                onProgress: { done, total in
                    // @Published 必须在主线程刷新；后台只负责算进度，切主线程改状态。
                    DispatchQueue.main.async {
                        self.update(id: task.id) {
                            $0.doneBytes = done
                            $0.size = total
                        }
                        self.sampleSpeed(id: task.id, done: done)
                        self.notify()
                    }
                },
                completion: { result in
                    DispatchQueue.main.async {
                        self.finishTask(taskId: task.id, result: result)
                    }
                }
            )
            // URLSession.delegate 只能在构造器绑定；会话用固定 identifier 的后台配置。
            let session = SessionFactory.backgroundSession(delegate: executor, queue: nil)
            executor.attach(session: session)
            self.executors[task.id] = executor
            executor.onBackgroundEventsFinished = { AppDelegate.callBackgroundCompletionHandler() }
            executor.execute(task: task, partURL: partFile)
        }
    }

    private func finishTask(taskId: UUID, result: DownloadResult) {
        executors[taskId] = nil
        runningId = nil
        pauseRequested.remove(taskId)
        speeds[taskId] = nil
        lastSample[taskId] = nil

        switch result {
        case .completed(let localPath, let size, let sha):
            update(id: taskId) {
                $0.state = .completed
                $0.localPath = localPath
                $0.size = size
                $0.doneBytes = size
                $0.sha256 = sha
                $0.finishSec = max(0, Int64(Date().timeIntervalSince1970) - $0.startTs)
                $0.err = ""
            }
        case .paused:
            update(id: taskId) { $0.state = .paused }
        case .failed(let err):
            update(id: taskId) { $0.state = .failed; $0.err = err }
        }
        persist()
        notify()
        schedule()
    }

    // MARK: - 路径

    private func partFileURL(for task: DownloadTask) -> URL {
        AppDirectories.downloads.appendingPathComponent(task.name + ".part")
    }

    private func destinationURL(for task: DownloadTask) -> URL {
        AppDirectories.downloads.appendingPathComponent(task.name)
    }

    // MARK: - 本机文件列表

    // 扫描 Downloads 目录，与任务记录合并出文件列表。
    func fileRecords() -> [FileRecord] {
        let urls = AppDirectories.files(in: AppDirectories.downloads)
        var records: [FileRecord] = []
        for url in urls {
            let name = url.lastPathComponent
            guard !name.hasSuffix(".part"), !name.hasSuffix(".meta") else { continue }
            let size = AppDirectories.fileSize(of: url)
            let sha = tasks.first(where: { $0.localPath == url.path })?.sha256 ?? ""
            records.append(FileRecord(name: name, path: url.path, size: size, sha256: sha))
        }
        return records.sorted { $0.name < $1.name }
    }

    func renameFile(path: String, newName: String) -> Bool {
        let oldURL = URL(fileURLWithPath: path)
        let safe = safeFileName(newName, fallback: oldURL.lastPathComponent)
        let newURL = AppDirectories.downloads.appendingPathComponent(safe)
        guard newURL.path != oldURL.path else { return true }
        do {
            if FileManager.default.fileExists(atPath: newURL.path) { return false }
            try FileManager.default.moveItem(at: oldURL, to: newURL)
            if let index = tasks.firstIndex(where: { $0.localPath == path }) {
                update(id: tasks[index].id) { $0.localPath = newURL.path; $0.name = safe }
            }
            persist()
            notify()
            return true
        } catch {
            return false
        }
    }

    func deleteFile(path: String) {
        let url = URL(fileURLWithPath: path)
        AppDirectories.removeFile(at: url)
        if let index = tasks.firstIndex(where: { $0.localPath == path }) {
            update(id: tasks[index].id) { $0.localPath = ""; $0.sha256 = "" }
        }
        persist()
        notify()
    }

    // MARK: - 内部工具

    private func update(id: UUID, _ block: (inout DownloadTask) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        block(&tasks[index])
    }

    private func persist() {
        store.save(tasks)
    }

    // 按 0.5 秒窗口估算瞬时速率，避免数据来回跳。
    private func sampleSpeed(id: UUID, done: Int64) {
        let now = Date().timeIntervalSince1970
        if let prev = lastSample[id] {
            let dt = now - prev.ts
            if dt >= 0.5 {
                let bps = Int64(Double(done - prev.done) / dt)
                speeds[id] = max(0, bps)
                lastSample[id] = (done, now)
            }
        } else {
            lastSample[id] = (done, now)
        }
    }

    private func notify() {
        DispatchQueue.main.async { self.objectWillChange.send() }
    }

    private func isValidHTTPURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme, scheme == "http" || scheme == "https" else { return false }
        guard let host = url.host, !host.isEmpty else { return false }
        return true
    }

    private func safeFileName(_ name: String, fallback: String) -> String {
        var cleaned = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "?", with: "-")
            .replacingOccurrences(of: "*", with: "-")
            .replacingOccurrences(of: "\"", with: "-")
            .replacingOccurrences(of: "<", with: "-")
            .replacingOccurrences(of: ">", with: "-")
            .replacingOccurrences(of: "|", with: "-")
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        let fb = fallback
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
        return cleaned.isEmpty ? (fb.isEmpty ? "downloaded-file" : fb) : cleaned
    }
}
