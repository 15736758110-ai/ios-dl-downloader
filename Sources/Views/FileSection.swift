import SwiftUI
import UIKit

// 手机端本机文件：已下载到沙盒 Downloads；可分享导出、内联重命名、删除，不弹确认框。
struct FileSection: View {
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    var body: some View {
        SectionCard(title: localization.t("filesTitle"), sub: localization.t("filesSub")) {
            let records = manager.fileRecords()
            if records.isEmpty {
                Text(localization.t("fileEmpty"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(records) { record in
                    FileRow(record: record)
                }
            }
        }
    }
}

private struct FileRow: View {
    let record: FileRecord
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    @State private var editing: Bool = false
    @State private var newName: String = ""
    @State private var showShare: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(2)
                    Text(ByteFormat.bytes(record.size))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            if !record.sha256.isEmpty {
                Text("\(localization.t("hashCol")): \(record.sha256)")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            if editing {
                TextField(localization.t("renamePrompt"), text: $newName)
                    .padding(8)
                    .background(Color(.systemBackground))
                    .cornerRadius(8)
                HStack(spacing: 10) {
                    Button(action: saveRename) {
                        Text(localization.t("ok"))
                            .font(.caption)
                            .padding(7)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                    Button(action: { editing = false }) {
                        Text(localization.t("cancel"))
                            .font(.caption)
                            .padding(7)
                            .background(Color(.systemBackground))
                            .foregroundColor(.secondary)
                            .cornerRadius(8)
                    }
                }
            }

            HStack(spacing: 10) {
                smallButton(title: localization.t("shareBtn"), icon: "square.and.arrow.up", color: .blue) {
                    showShare = true
                }
                smallButton(title: localization.t("renameBtn"), icon: "pencil", color: .orange) {
                    newName = record.name
                    editing = true
                }
                smallButton(title: localization.t("deleteBtn"), icon: "trash", color: .red) {
                    manager.deleteFile(path: record.path)
                }
                Spacer()
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .sheet(isPresented: $showShare) {
            ShareSheet(urls: [URL(fileURLWithPath: record.path)])
        }
    }

    private func saveRename() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            _ = manager.renameFile(path: record.path, newName: trimmed)
        }
        editing = false
    }

    private func smallButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.caption)
            .padding(7)
            .background(color.opacity(0.12))
            .foregroundColor(color)
            .cornerRadius(8)
        }
    }
}

// 系统分享导出面板。
struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
