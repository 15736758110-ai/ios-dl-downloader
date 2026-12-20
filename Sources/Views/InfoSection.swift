import SwiftUI

// 软件特点、使用说明与免责声明（手机端本机下载口径）。
struct InfoSection: View {
    @EnvironmentObject var localization: LocalizationStore

    var body: some View {
        SectionCard(title: localization.t("featTitle"), sub: "") {
            VStack(alignment: .leading, spacing: 6) {
                bullet(localization.t("feat1"))
                bullet(localization.t("feat2"))
                bullet(localization.t("feat3"))
                bullet(localization.t("feat4"))
            }
        }

        SectionCard(title: localization.t("stepTitle"), sub: "") {
            VStack(alignment: .leading, spacing: 6) {
                bullet(localization.t("step1"))
                bullet(localization.t("step2"))
                bullet(localization.t("step3"))
                bullet(localization.t("step4"))
            }
        }

        Text(localization.t("disclaimer"))
            .font(.system(size: 10))
            .foregroundColor(.secondary)
            .padding(12)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundColor(.accentColor)
            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
        }
    }
}
