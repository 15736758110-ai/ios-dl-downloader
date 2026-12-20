import Foundation

// 分片断点续传 sidecar：每个 .part 配一个 .part.meta，记录各路已写字节偏移。
// 格式（单行，分号分隔）：dlmeta1;total=<n>;lanes=<n>;w0=..;w1=..;...
// 校验：版本头、total 一致、lanes 一致、每路 written 不超出本路区间；任一不符判无效。
enum MetaStore {
    static func metaURL(forPart partURL: URL) -> URL {
        partURL.appendingPathExtension("meta")
    }

    static func save(partURL: URL, total: Int64, laneWritten: [Int64]) {
        let meta = metaURL(forPart: partURL)
        let tmp = meta.appendingPathExtension("tmp")
        var line = "dlmeta1;total=\(total);lanes=\(laneWritten.count)"
        for (i, w) in laneWritten.enumerated() {
            line += ";w\(i)=\(w)"
        }
        do {
            try line.write(to: tmp, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(at: meta)
            try FileManager.default.moveItem(at: tmp, to: meta)
        } catch {
            try? FileManager.default.removeItem(at: tmp)
        }
    }

    static func load(partURL: URL, total: Int64, lanes: Int) -> [Int64]? {
        let meta = metaURL(forPart: partURL)
        guard let raw = try? String(contentsOf: meta, encoding: .utf8) else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("dlmeta1;") else { return nil }

        var mTotal: Int64 = -1
        var mLanes: Int = -1
        var w = [Int64](repeating: 0, count: lanes)

        let segments = trimmed.components(separatedBy: ";")
        for seg in segments {
            let kv = seg.components(separatedBy: "=")
            guard kv.count == 2 else { continue }
            let key = kv[0]
            let value = Int64(kv[1]) ?? -1
            if key == "total" {
                mTotal = value
            } else if key == "lanes" {
                mLanes = Int(value)
            } else if key.hasPrefix("w") {
                let idx = Int(key.dropFirst()) ?? -1
                if idx >= 0 && idx < lanes { w[idx] = max(0, value) }
            }
        }

        if mTotal != total || mLanes != lanes { return nil }

        let seg = total / Int64(lanes)
        for i in 0..<lanes {
            let lo = Int64(i) * seg
            let hi = (i == lanes - 1) ? total - 1 : (Int64(i) + 1) * seg - 1
            let span = hi - lo + 1
            if w[i] > span { return nil }
        }
        return w
    }

    static func remove(partURL: URL) {
        try? FileManager.default.removeItem(at: partURL)
        try? FileManager.default.removeItem(at: metaURL(forPart: partURL))
    }
}
