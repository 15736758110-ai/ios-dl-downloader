import SwiftUI

// 分区卡片：标题 + 副标说明 + 内容区。标题标清对象归属（手机端本机下载）。
struct SectionCard<Content: View>: View {
    let title: String
    let sub: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                if !sub.isEmpty {
                    Text(sub)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            content
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }
}

// 最小号功能标注：贴在按钮/控件下方，言简意赅说明作用。
struct MiniNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundColor(.secondary)
            .lineLimit(2)
    }
}

// 状态标签配色。
extension DownloadState {
    var badgeColor: Color {
        switch self {
        case .queued: return .orange
        case .downloading: return .blue
        case .paused: return .gray
        case .completed: return .green
        case .failed: return .red
        case .cancelled: return .gray
        }
    }
}
