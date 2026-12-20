import Foundation

// 体积与下载速度的统一格式化。
enum ByteFormat {
    static func bytes(_ value: Int64) -> String {
        let normalized = max(0, value)
        if normalized < 1024 {
            return "\(normalized) B"
        }
        let kilobytes = Double(normalized) / 1024.0
        if kilobytes < 1024 {
            return String(format: "%.1f KB", kilobytes)
        }
        let megabytes = kilobytes / 1024.0
        if megabytes < 1024 {
            return String(format: "%.1f MB", megabytes)
        }
        let gigabytes = megabytes / 1024.0
        return String(format: "%.2f GB", gigabytes)
    }

    static func speed(_ bytesPerSecond: Int64) -> String {
        bytes(bytesPerSecond) + "/s"
    }

    // 秒数格式化为 mm:ss 或 hh:mm:ss。
    static func duration(_ seconds: Int64) -> String {
        let total = max(0, seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}
