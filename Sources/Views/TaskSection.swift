import SwiftUI

// 手机端本机下载任务列表：进度、大小、状态、操作；清空记录不弹确认框。
struct TaskSection: View {
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    var body: some View {
        SectionCard(title: localization.t("tasksTitle"), sub: localization.t("tasksSub")) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Spacer()
                    Button(action: { manager.clearFinished() }) {
                        HStack {
                            Image(systemName: "eraser")
                            Text(localization.t("clearTasksBtn"))
                        }
                        .font(.caption)
                        .padding(8)
                        .background(Color(.systemBackground))
                        .foregroundColor(.red)
                        .cornerRadius(8)
                    }
                }

                if manager.tasks.isEmpty {
                    Text(localization.t("taskEmpty"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(manager.tasks) { task in
                        TaskRow(task: task)
                    }
                }
            }
        }
    }
}

private struct TaskRow: View {
    let task: DownloadTask
    @EnvironmentObject var manager: DownloadManager
    @EnvironmentObject var localization: LocalizationStore

    private var usedSeconds: Int64 {
        if task.state == .completed {
            return task.finishSec
        }
        if task.startTs > 0 {
            return Int64(Date().timeIntervalSince1970) - task.startTs
        }
        return 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(2)
                    Text(task.url)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(stateText)
                    .font(.caption2)
                    .padding(4)
                    .background(task.state.badgeColor.opacity(0.15))
                    .foregroundColor(task.state.badgeColor)
                    .cornerRadius(6)
            }

            ProgressView(value: task.progress)
                .tint(task.state.badgeColor)

            HStack(spacing: 12) {
                Text("\(ByteFormat.bytes(task.doneBytes)) / \(ByteFormat.bytes(task.size))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                if task.state == .downloading, let bps = manager.speeds[task.id], bps > 0 {
                    Text("\(localization.t("speed")) \(ByteFormat.speed(bps))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Text("\(localization.t("usedTime")) \(ByteFormat.duration(usedSeconds))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            if !task.err.isEmpty {
                Text(task.err)
                    .font(.caption2)
                    .foregroundColor(.red)
            }

            if !task.sha256.isEmpty {
                Text("\(localization.t("hashCol")): \(task.sha256)")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 10) {
                if task.state == .downloading || task.state == .queued {
                    actionButton(title: localization.t("pauseBtn"), icon: "pause.circle", color: .orange) {
                        manager.pause(id: task.id)
                    }
                }
                if task.state == .paused {
                    actionButton(title: localization.t("resumeBtn"), icon: "play.circle", color: .blue) {
                        manager.resume(id: task.id)
                    }
                }
                if task.state == .failed {
                    actionButton(title: localization.t("retryBtn"), icon: "arrow.clockwise.circle", color: .blue) {
                        manager.retry(id: task.id)
                    }
                }
                if task.state.canDelete {
                    actionButton(title: localization.t("deleteBtn"), icon: "trash.circle", color: .red) {
                        manager.removeTaskAndFile(id: task.id)
                    }
                }
                Spacer()
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    private var stateText: String {
        switch task.state {
        case .queued: return localization.t("stateQueued")
        case .downloading: return localization.t("stateDownloading")
        case .paused: return localization.t("statePaused")
        case .completed: return localization.t("stateCompleted")
        case .failed: return localization.t("stateFailed")
        case .cancelled: return localization.t("stateCancelled")
        }
    }

    private func actionButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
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
