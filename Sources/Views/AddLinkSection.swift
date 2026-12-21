import SwiftUI

// 手机端本机下载：粘贴链接加入本机队列；支持多行一次粘贴，重复链接自动跳过。
struct AddLinkSection: View {
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    @State private var urlText: String = ""
    @State private var nameText: String = ""

    var body: some View {
        SectionCard(title: localization.t("sendTitle"), sub: localization.t("sendSub")) {
            VStack(alignment: .leading, spacing: 8) {
                Text(localization.t("urlLabel"))
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextEditor(text: $urlText)
                    .frame(height: 100)
                    .padding(8)
                    .background(Color(.systemBackground))
                    .cornerRadius(10)
                MiniNote(text: localization.t("batchNote"))
                if !manager.inputError.isEmpty {
                    Text(manager.inputError)
                        .font(.caption2)
                        .foregroundColor(.red)
                }

                TextField(localization.t("nameLabel"), text: $nameText)
                    .padding(10)
                    .background(Color(.systemBackground))
                    .cornerRadius(10)

                HStack(spacing: 12) {
                    Button(action: startDownload) {
                        HStack {
                            Image(systemName: "arrow.down.circle.fill")
                            Text(localization.t("sendBtn"))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }

                    Button(action: clearInput) {
                        HStack {
                            Image(systemName: "trash")
                            Text(localization.t("clearBtn"))
                        }
                        .padding(10)
                        .background(Color(.systemBackground))
                        .foregroundColor(.red)
                        .cornerRadius(10)
                    }
                }
                MiniNote(text: localization.t("clearNote"))
            }
        }
    }

    private func startDownload() {
        let lines = urlText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let trimmedName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
        var addedAny = false
        for line in lines {
            if manager.enqueue(url: line, name: trimmedName) {
                addedAny = true
            }
        }
        if addedAny {
            urlText = ""
            nameText = ""
        }
    }

    private func clearInput() {
        urlText = ""
        nameText = ""
    }
}
