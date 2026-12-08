import SwiftUI

struct StatsSheetView: View {
    @ObservedObject var statsStore: FocusStatsStore
    @Environment(\.dismiss) private var dismiss
    @State private var showClearConfirm = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM/dd"
        return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("专注统计")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                if !statsStore.records.isEmpty {
                    Button("清空") {
                        showClearConfirm = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
                }
                Button("完成") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Summary Cards
                    HStack(spacing: 10) {
                        summaryCard(
                            title: "今日专注",
                            value: FocusStatsStore.formatDuration(statsStore.todayFocusSeconds),
                            sub: "\(statsStore.todaySessionCount) 次 · 微歇 \(statsStore.todayMicroBreakCount) 次",
                            accent: AppPhase.focusing.accentColor
                        )
                        summaryCard(
                            title: "累计专注",
                            value: FocusStatsStore.formatDuration(statsStore.totalFocusSeconds),
                            sub: "完成 \(statsStore.totalCompletedCycles) 轮 · 微歇 \(statsStore.totalMicroBreakCount) 次",
                            accent: AppPhase.longBreak.accentColor
                        )
                    }

                    // 7-day trend bar chart
                    VStack(alignment: .leading, spacing: 10) {
                        Text("近 7 天专注时长")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        let days = statsStore.last7DaysStats
                        let maxSec = max(60, days.map(\.focusSeconds).max() ?? 60)

                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach(days) { day in
                                VStack(spacing: 5) {
                                    Text(shortMinutes(day.focusSeconds))
                                        .font(.system(size: 9, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(day.focusSeconds > 0 ? .secondary : .quaternary)

                                    ZStack(alignment: .bottom) {
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(Color.primary.opacity(0.05))
                                            .frame(height: 68)

                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(day.isToday ? AppPhase.focusing.accentColor : AppPhase.focusing.accentColor.opacity(0.45))
                                            .frame(height: barHeight(seconds: day.focusSeconds, maxSeconds: maxSec))
                                    }
                                    .frame(maxWidth: .infinity)

                                    Text(day.label)
                                        .font(.system(size: 10, weight: day.isToday ? .semibold : .regular))
                                        .foregroundStyle(day.isToday ? .primary : .secondary)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    // History list
                    VStack(alignment: .leading, spacing: 8) {
                        Text("专注记录")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        if statsStore.records.isEmpty {
                            VStack(spacing: 6) {
                                Image(systemName: "clock.badge.checkmark")
                                    .font(.system(size: 24))
                                    .foregroundStyle(.tertiary)
                                Text("暂无记录")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Text("完成一轮专注或专注满 10 秒后点击「结束」将自动记录")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.tertiary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            VStack(spacing: 6) {
                                ForEach(statsStore.records.prefix(50)) { record in
                                    recordRow(record)
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 400, height: 520)
        .alert("确定清空所有专注统计？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                statsStore.clearAll()
            }
        } message: {
            Text("清空后历史专注时长与记录将无法恢复。")
        }
    }

    private func summaryCard(title: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(sub)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func recordRow(_ record: FocusSessionRecord) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(record.completedCycle ? AppPhase.focusing.accentColor : Color.secondary.opacity(0.45))
                .frame(width: 7, height: 7)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(FocusStatsStore.formatDuration(record.focusSeconds))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(record.completedCycle ? "完成一轮" : "提前结束")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(record.completedCycle ? AppPhase.focusing.accentColor : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            (record.completedCycle ? AppPhase.focusing.accentColor : Color.primary).opacity(0.08),
                            in: Capsule()
                        )
                }

                Text("\(friendlyDay(record.startDate)) \(Self.timeFormatter.string(from: record.startDate))–\(Self.timeFormatter.string(from: record.endDate)) · 微歇 \(record.microBreakCount) 次")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                statsStore.deleteRecord(record)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("删除此条记录")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func barHeight(seconds: Int, maxSeconds: Int) -> CGFloat {
        guard seconds > 0 else { return 0 }
        let ratio = min(1.0, Double(seconds) / Double(max(1, maxSeconds)))
        return max(6, CGFloat(ratio) * 68)
    }

    private func shortMinutes(_ seconds: Int) -> String {
        if seconds <= 0 { return "" }
        if seconds < 60 { return "\(seconds)s" }
        return "\(seconds / 60)m"
    }

    private func friendlyDay(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInYesterday(date) { return "昨天" }
        return Self.dateFormatter.string(from: date)
    }
}
