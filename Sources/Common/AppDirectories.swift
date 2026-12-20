import Foundation

// 本机应用目录：下载文件统一放在 Documents/Downloads 下。
// 目录不存在时自动创建；文件复制、删除、体积查询在此集中处理。
enum AppDirectories {
    private static let fileManager = FileManager.default

    static var documents: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var root: URL { documents }

    static var downloads: URL {
        folder("Downloads")
    }

    static func folder(_ name: String) -> URL {
        let url = documents.appendingPathComponent(name, isDirectory: true)
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    static func fileSize(of url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]) else {
            return 0
        }
        return Int64(values.fileSize ?? 0)
    }

    static func removeFile(at url: URL) {
        if fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }

    // 列出下载目录内全部文件（不递归，跳过隐藏项）。
    static func files(in folder: URL) -> [URL] {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return contents.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
