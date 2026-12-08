import Foundation
import SwiftUI

enum AppPhase: String, Equatable {
    case idle
    case focusing
    case microBreak
    case longBreak

    var title: String {
        switch self {
        case .idle: return "准备专注"
        case .focusing: return "专注中"
        case .microBreak: return "闭眼微歇"
        case .longBreak: return "大休息"
        }
    }

    var accentColor: Color {
        switch self {
        case .idle: return Color(red: 0.34, green: 0.45, blue: 0.92)
        case .focusing: return Color(red: 0.20, green: 0.56, blue: 0.58)
        case .microBreak: return Color(red: 0.85, green: 0.54, blue: 0.22)
        case .longBreak: return Color(red: 0.36, green: 0.52, blue: 0.86)
        }
    }
}

enum SoundTheme: String, CaseIterable, Identifiable, Codable {
    case feltPiano
    case windChime
    case waterDrop
    case singingBowl

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .feltPiano: return "柔音钢琴"
        case .windChime: return "轻柔风铃"
        case .waterDrop: return "空灵水韵"
        case .singingBowl: return "禅意颂钵"
        }
    }

    static func fromStoredValue(_ raw: String?) -> SoundTheme {
        guard let raw else { return .feltPiano }
        if let exact = SoundTheme(rawValue: raw) {
            return exact
        }
        // Migrate legacy stored values (wood/system removed)
        switch raw {
        case "chime": return .windChime
        case "bowl": return .singingBowl
        default: return .feltPiano
        }
    }
}

enum SoundCue {
    case microBreakStart
    case microBreakEnd
    case phaseComplete
}

enum TimerPreset: String, CaseIterable, Identifiable {
    case classic
    case deepWork
    case quickDemo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "原版 90/20"
        case .deepWork: return "深度工作"
        case .quickDemo: return "快速体验"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: return "3–5分随机 · 10秒微歇 · 90分/20分"
        case .deepWork: return "8–15分随机 · 15秒微歇 · 90分/20分"
        case .quickDemo: return "12–20秒随机 · 5秒微歇 · 2分/1分"
        }
    }
}

@MainActor
final class FocusSettings: ObservableObject {
    private enum Keys {
        static let minIntervalSeconds = "fc.minIntervalSeconds"
        static let maxIntervalSeconds = "fc.maxIntervalSeconds"
        static let microBreakSeconds = "fc.microBreakSeconds"
        static let focusDurationMinutes = "fc.focusDurationMinutes"
        static let longBreakMinutes = "fc.longBreakMinutes"
        static let soundTheme = "fc.soundTheme"
        static let soundVolume = "fc.soundVolume"
        static let showFloatingHUD = "fc.showFloatingHUD"
        static let autoStartNextCycle = "fc.autoStartNextCycle"
        static let demoMode = "fc.demoMode"
        static let alwaysOnTop = "fc.alwaysOnTop"
    }

    @Published var minIntervalSeconds: Int {
        didSet {
            if minIntervalSeconds < 5 { minIntervalSeconds = 5 }
            if maxIntervalSeconds < minIntervalSeconds {
                maxIntervalSeconds = minIntervalSeconds
            }
            UserDefaults.standard.set(minIntervalSeconds, forKey: Keys.minIntervalSeconds)
        }
    }

    @Published var maxIntervalSeconds: Int {
        didSet {
            if maxIntervalSeconds < minIntervalSeconds {
                maxIntervalSeconds = minIntervalSeconds
            }
            UserDefaults.standard.set(maxIntervalSeconds, forKey: Keys.maxIntervalSeconds)
        }
    }

    @Published var microBreakSeconds: Int {
        didSet {
            if microBreakSeconds < 3 { microBreakSeconds = 3 }
            if microBreakSeconds > 120 { microBreakSeconds = 120 }
            UserDefaults.standard.set(microBreakSeconds, forKey: Keys.microBreakSeconds)
        }
    }

    @Published var focusDurationMinutes: Int {
        didSet {
            if focusDurationMinutes < 1 { focusDurationMinutes = 1 }
            if focusDurationMinutes > 180 { focusDurationMinutes = 180 }
            UserDefaults.standard.set(focusDurationMinutes, forKey: Keys.focusDurationMinutes)
        }
    }

    @Published var longBreakMinutes: Int {
        didSet {
            if longBreakMinutes < 1 { longBreakMinutes = 1 }
            if longBreakMinutes > 60 { longBreakMinutes = 60 }
            UserDefaults.standard.set(longBreakMinutes, forKey: Keys.longBreakMinutes)
        }
    }

    @Published var soundTheme: SoundTheme {
        didSet {
            UserDefaults.standard.set(soundTheme.rawValue, forKey: Keys.soundTheme)
        }
    }

    @Published var soundVolume: Double {
        didSet {
            UserDefaults.standard.set(soundVolume, forKey: Keys.soundVolume)
        }
    }

    @Published var showFloatingHUD: Bool {
        didSet {
            UserDefaults.standard.set(showFloatingHUD, forKey: Keys.showFloatingHUD)
        }
    }

    @Published var autoStartNextCycle: Bool {
        didSet {
            UserDefaults.standard.set(autoStartNextCycle, forKey: Keys.autoStartNextCycle)
        }
    }

    @Published var isDemoMode: Bool {
        didSet {
            UserDefaults.standard.set(isDemoMode, forKey: Keys.demoMode)
        }
    }

    @Published var isAlwaysOnTop: Bool {
        didSet {
            UserDefaults.standard.set(isAlwaysOnTop, forKey: Keys.alwaysOnTop)
        }
    }

    init() {
        let ud = UserDefaults.standard
        let savedMin = ud.integer(forKey: Keys.minIntervalSeconds)
        let savedMax = ud.integer(forKey: Keys.maxIntervalSeconds)
        let savedMicro = ud.integer(forKey: Keys.microBreakSeconds)
        let savedFocus = ud.integer(forKey: Keys.focusDurationMinutes)
        let savedLong = ud.integer(forKey: Keys.longBreakMinutes)

        let initMin = savedMin > 0 ? savedMin : 180 // 3 min
        let initMax = savedMax >= initMin ? savedMax : max(initMin, 300) // 5 min
        self.minIntervalSeconds = initMin
        self.maxIntervalSeconds = initMax
        self.microBreakSeconds = savedMicro > 0 ? savedMicro : 10 // 10 sec
        self.focusDurationMinutes = savedFocus > 0 ? savedFocus : 90 // 90 min
        self.longBreakMinutes = savedLong > 0 ? savedLong : 20 // 20 min

        let theme = SoundTheme.fromStoredValue(ud.string(forKey: Keys.soundTheme))
        self.soundTheme = theme
        ud.set(theme.rawValue, forKey: Keys.soundTheme)

        if ud.object(forKey: Keys.soundVolume) != nil {
            self.soundVolume = ud.double(forKey: Keys.soundVolume)
        } else {
            self.soundVolume = 0.72
        }

        if ud.object(forKey: Keys.showFloatingHUD) != nil {
            self.showFloatingHUD = ud.bool(forKey: Keys.showFloatingHUD)
        } else {
            self.showFloatingHUD = true
        }

        if ud.object(forKey: Keys.autoStartNextCycle) != nil {
            self.autoStartNextCycle = ud.bool(forKey: Keys.autoStartNextCycle)
        } else {
            self.autoStartNextCycle = true
        }

        self.isDemoMode = ud.bool(forKey: Keys.demoMode)
        self.isAlwaysOnTop = ud.bool(forKey: Keys.alwaysOnTop)
    }

    var minIntervalMinutes: Int {
        get { max(1, minIntervalSeconds / 60) }
        set {
            isDemoMode = false
            let secs = max(1, newValue) * 60
            minIntervalSeconds = secs
            if maxIntervalSeconds < secs {
                maxIntervalSeconds = secs
            }
        }
    }

    var maxIntervalMinutes: Int {
        get { max(minIntervalMinutes, maxIntervalSeconds / 60) }
        set {
            isDemoMode = false
            let secs = max(minIntervalMinutes, newValue) * 60
            maxIntervalSeconds = secs
        }
    }

    var intervalSummary: String {
        if isDemoMode || minIntervalSeconds < 60 || maxIntervalSeconds < 60 {
            if minIntervalSeconds == maxIntervalSeconds {
                return "\(minIntervalSeconds) 秒"
            }
            return "\(minIntervalSeconds)–\(maxIntervalSeconds) 秒"
        } else {
            let minM = minIntervalSeconds / 60
            let maxM = maxIntervalSeconds / 60
            if minM == maxM {
                return "\(minM) 分钟"
            }
            return "\(minM)–\(maxM) 分钟"
        }
    }

    func applyPreset(_ preset: TimerPreset) {
        switch preset {
        case .classic:
            isDemoMode = false
            minIntervalSeconds = 3 * 60
            maxIntervalSeconds = 5 * 60
            microBreakSeconds = 10
            focusDurationMinutes = 90
            longBreakMinutes = 20
        case .deepWork:
            isDemoMode = false
            minIntervalSeconds = 8 * 60
            maxIntervalSeconds = 15 * 60
            microBreakSeconds = 15
            focusDurationMinutes = 90
            longBreakMinutes = 20
        case .quickDemo:
            isDemoMode = true
            minIntervalSeconds = 12
            maxIntervalSeconds = 20
            microBreakSeconds = 5
            focusDurationMinutes = 2
            longBreakMinutes = 1
        }
    }
}
