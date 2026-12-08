import Foundation

struct FocusSessionRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    let focusSeconds: Int
    let microBreakCount: Int
    let completedCycle: Bool

    init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date,
        focusSeconds: Int,
        microBreakCount: Int,
        completedCycle: Bool
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.focusSeconds = focusSeconds
        self.microBreakCount = microBreakCount
        self.completedCycle = completedCycle
    }
}

struct DailyFocusStat: Identifiable {
    let id: Date
    let date: Date
    let label: String
    let focusSeconds: Int
    let isToday: Bool
}

@MainActor
final class FocusStatsStore: ObservableObject {
    @Published private(set) var records: [FocusSessionRecord] = []

    private let fileURL: URL?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("FocusChime", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("stats.json")
        load()
    }

    init(previewRecords: [FocusSessionRecord]) {
        self.fileURL = nil
        self.records = previewRecords.sorted { $0.endDate > $1.endDate }
    }

    func addRecord(
        startDate: Date,
        endDate: Date,
        focusSeconds: Int,
        microBreakCount: Int,
        completedCycle: Bool
    ) {
        guard focusSeconds >= 10 else { return }
        let record = FocusSessionRecord(
            startDate: startDate,
            endDate: endDate,
            focusSeconds: focusSeconds,
            microBreakCount: microBreakCount,
            completedCycle: completedCycle
        )
        records.insert(record, at: 0)
        save()
    }

    func deleteRecord(_ record: FocusSessionRecord) {
        records.removeAll { $0.id == record.id }
        save()
    }

    func clearAll() {
        records.removeAll()
        save()
    }

    // MARK: - Aggregations

    var todayFocusSeconds: Int {
        let cal = Calendar.current
        return records
            .filter { cal.isDateInToday($0.endDate) }
            .reduce(0) { $0 + $1.focusSeconds }
    }

    var todaySessionCount: Int {
        let cal = Calendar.current
        return records.filter { cal.isDateInToday($0.endDate) }.count
    }

    var todayMicroBreakCount: Int {
        let cal = Calendar.current
        return records
            .filter { cal.isDateInToday($0.endDate) }
            .reduce(0) { $0 + $1.microBreakCount }
    }

    var totalFocusSeconds: Int {
        records.reduce(0) { $0 + $1.focusSeconds }
    }

    var totalCompletedCycles: Int {
        records.filter { $0.completedCycle }.count
    }

    var totalMicroBreakCount: Int {
        records.reduce(0) { $0 + $1.microBreakCount }
    }

    var last7DaysStats: [DailyFocusStat] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let weekdaySymbols = ["日", "一", "二", "三", "四", "五", "六"]

        return (0..<7).reversed().compactMap { offset -> DailyFocusStat? in
            guard let day = cal.date(byAdding: .day, value: -offset, to: todayStart) else { return nil }
            let total = records
                .filter { cal.isDate($0.endDate, inSameDayAs: day) }
                .reduce(0) { $0 + $1.focusSeconds }
            let wd = cal.component(.weekday, from: day)
            let label = offset == 0 ? "今" : weekdaySymbols[max(0, min(6, wd - 1))]
            return DailyFocusStat(
                id: day,
                date: day,
                label: label,
                focusSeconds: total,
                isToday: offset == 0
            )
        }
    }

    static func formatDuration(_ seconds: Int) -> String {
        if seconds <= 0 { return "0 分钟" }
        if seconds < 60 { return "\(seconds) 秒" }
        let totalMinutes = seconds / 60
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours == 0 {
            return "\(mins) 分钟"
        } else if mins == 0 {
            return "\(hours) 小时"
        } else {
            return "\(hours)h \(mins)m"
        }
    }

    // MARK: - Persistence

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([FocusSessionRecord].self, from: data) {
            self.records = decoded.sorted { $0.endDate > $1.endDate }
        }
    }

    private func save() {
        guard let fileURL else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(records) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
