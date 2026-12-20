import Foundation

// 下载任务状态。对应 PS4 端 TASK_* 枚举。
enum DownloadState: String, Codable {
    case queued
    case downloading
    case paused
    case completed
    case failed
    case cancelled

    var isActive: Bool {
        self == .queued || self == .downloading || self == .paused
    }

    var canDelete: Bool {
        self != .downloading && self != .queued
    }
}

// 单个下载任务记录。持久化到 JSON；分片进度由 laneWritten 配合 .part.meta 续传。
struct DownloadTask: Identifiable, Codable {
    let id: UUID
    var url: String
    var name: String
    var state: DownloadState
    var size: Int64
    var doneBytes: Int64
    var sha256: String
    var err: String
    var localPath: String
    var laneWritten: [Int64]
    var lanes: Int
    var startTs: Int64
    var finishSec: Int64
    var mtime: Int64

    init(id: UUID = UUID(),
         url: String,
         name: String,
         state: DownloadState,
         size: Int64 = 0,
         doneBytes: Int64 = 0,
         sha256: String = "",
         err: String = "",
         localPath: String = "",
         laneWritten: [Int64] = [],
         lanes: Int = DownloadConfig.laneCount,
         startTs: Int64 = 0,
         finishSec: Int64 = 0,
         mtime: Int64 = Int64(Date().timeIntervalSince1970)) {
        self.id = id
        self.url = url.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.state = state
        self.size = max(0, size)
        self.doneBytes = max(0, doneBytes)
        self.sha256 = sha256
        self.err = err
        self.localPath = localPath
        self.laneWritten = laneWritten
        self.lanes = lanes
        self.startTs = startTs
        self.finishSec = finishSec
        self.mtime = mtime
    }

    // 旧记录解码后统一兜底数值范围与空白字符。
    func sanitized() -> DownloadTask {
        DownloadTask(
            id: id,
            url: url,
            name: name,
            state: state,
            size: size,
            doneBytes: doneBytes,
            sha256: sha256,
            err: err,
            localPath: localPath,
            laneWritten: laneWritten,
            lanes: lanes,
            startTs: startTs,
            finishSec: finishSec,
            mtime: mtime
        )
    }

    var progress: Double {
        guard size > 0 else { return 0 }
        return min(1, max(0, Double(doneBytes) / Double(size)))
    }
}

// 本机已下载文件记录（用于「本机文件」列表）。
struct FileRecord: Identifiable, Codable {
    let id: UUID
    var name: String
    var path: String
    var size: Int64
    var sha256: String
    var mtime: Int64

    init(id: UUID = UUID(), name: String, path: String, size: Int64, sha256: String = "", mtime: Int64 = Int64(Date().timeIntervalSince1970)) {
        self.id = id
        self.name = name
        self.path = path
        self.size = size
        self.sha256 = sha256
        self.mtime = mtime
    }
}
