import SwiftUI

// 手机端本机下载限速：令牌桶全局额度，多路共享；0 为不限速。
struct RateLimitSection: View {
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    private var optionLabels: [String] {
        DownloadConfig.rateOptions.map { label(for: $0) }
    }

    var body: some View {
        SectionCard(title: localization.t("rateTitle"), sub: localization.t("rateSub")) {
            VStack(alignment: .leading, spacing: 10) {
                Picker("", selection: Binding(
                    get: { manager.currentRateLimit() },
                    set: { manager.setRateLimit($0) }
                )) {
                    ForEach(0..<DownloadConfig.rateOptions.count, id: \.self) { i in
                        Text(label(for: DownloadConfig.rateOptions[i]))
                            .tag(DownloadConfig.rateOptions[i])
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                MiniNote(text: localization.t("rateNote"))
            }
        }
    }

    private func label(for bps: Int64) -> String {
        switch bps {
        case 0: return localization.t("rateNone")
        case 1_048_576: return localization.t("rate1")
        case 2_097_152: return localization.t("rate2")
        case 5_242_880: return localization.t("rate5")
        default: return ByteFormat.speed(bps)
        }
    }
}
