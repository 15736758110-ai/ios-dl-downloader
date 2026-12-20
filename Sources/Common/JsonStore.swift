import Foundation

// 通用 JSON 持久化：把 Codable 数组保存到 Documents 下的单个 JSON 文件。
struct JsonStore<T: Codable> {
    let fileName: String

    private var fileURL: URL {
        AppDirectories.documents
            .appendingPathComponent(fileName)
            .appendingPathExtension("json")
    }

    func load() -> [T] {
        guard let data = try? Data(contentsOf: fileURL) else {
            return []
        }
        guard let items = try? JSONDecoder().decode([T].self, from: data) else {
            return []
        }
        return items
    }

    func save(_ items: [T]) {
        guard let data = try? JSONEncoder().encode(items) else {
            return
        }
        try? data.write(to: fileURL, options: .atomic)
    }
}
