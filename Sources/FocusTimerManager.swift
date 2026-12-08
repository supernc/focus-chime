import Foundation
import Combine

@MainActor
final class FocusTimerManager: ObservableObject {
    @Published private(set) var phase: AppPhase = .idle
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var cycleNumber: Int = 1
    @Published private(set) var microBreakCount: Int = 0

    // Remaining seconds for the active display timer
    @Published private(set) var focusRemaining: TimeInterval
    @Published private(set) var microBreakRemaining: TimeInterval
    @Published private(set) var longBreakRemaining: TimeInterval

    // Progress 0.0 -> 1.0 for the circular ring
    @Published private(set) var progress: Double = 0.0

    let settings: FocusSettings
    let statsStore: FocusStatsStore

    // Callbacks for HUD / Menu Bar updates
    var onMicroBreakStart: (() -> Void)?
    var onMicroBreakEnd: (() -> Void)?
    var onStatusChanged: (() -> Void)?

    private var timer: Timer?
    private var lastTickDate: Date?
    private var nextChimeCountdown: TimeInterval = 0
    private var activityToken: NSObjectProtocol?
    private var settingsCancellables = Set<AnyCancellable>()

    // Track actual focus time for the current round
    private var currentSessionStartDate: Date?
    private var currentSessionFocusSeconds: TimeInterval = 0

    private var totalFocusSeconds: TimeInterval {
        TimeInterval(settings.focusDurationMinutes * 60)
    }

    private var totalMicroBreakSeconds: TimeInterval {
        TimeInterval(settings.microBreakSeconds)
    }

    private var totalLongBreakSeconds: TimeInterval {
        TimeInterval(settings.longBreakMinutes * 60)
    }

    init(settings: FocusSettings, statsStore: FocusStatsStore) {
        self.settings = settings
        self.statsStore = statsStore
        self.focusRemaining = TimeInterval(settings.focusDurationMinutes * 60)
        self.microBreakRemaining = TimeInterval(settings.microBreakSeconds)
        self.longBreakRemaining = TimeInterval(settings.longBreakMinutes * 60)

        // When idle, reflect updated settings immediately on the main display
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.phase == .idle {
                        self.focusRemaining = self.totalFocusSeconds
                        self.microBreakRemaining = self.totalMicroBreakSeconds
                        self.longBreakRemaining = self.totalLongBreakSeconds
                        self.progress = 0
                        self.onStatusChanged?()
                    }
                }
            }
            .store(in: &settingsCancellables)
    }

    var displayRemaining: TimeInterval {
        switch phase {
        case .idle, .focusing: return focusRemaining
        case .microBreak: return microBreakRemaining
        case .longBreak: return longBreakRemaining
        }
    }

    var formattedMainTime: String {
        switch phase {
        case .microBreak:
            let secs = max(0, Int(ceil(microBreakRemaining)))
            return String(format: "%02d", secs)
        case .idle, .focusing, .longBreak:
            return formatMMSS(displayRemaining)
        }
    }

    var menuBarTitle: String {
        switch phase {
        case .idle:
            return ""
        case .focusing:
            return isPaused ? "暂停" : formatMMSS(focusRemaining)
        case .microBreak:
            let secs = max(0, Int(ceil(microBreakRemaining)))
            return isPaused ? "暂停" : "微歇 \(secs)s"
        case .longBreak:
            return isPaused ? "暂停" : "休 \(formatMMSS(longBreakRemaining))"
        }
    }

    func formatMMSS(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Actions

    func startFocus(resetCycle: Bool = false, stopAudio: Bool = true) {
        if stopAudio {
            SoundEngine.shared.stop()
        }
        if resetCycle {
            cycleNumber = 1
        }
        phase = .focusing
        isPaused = false
        microBreakCount = 0
        currentSessionStartDate = Date()
        currentSessionFocusSeconds = 0
        focusRemaining = totalFocusSeconds
        microBreakRemaining = totalMicroBreakSeconds
        longBreakRemaining = totalLongBreakSeconds
        scheduleNextRandomChime()
        updateProgress()
        beginNoAppNap()
        startTicker()
        onStatusChanged?()
    }

    func togglePause() {
        guard phase != .idle else {
            startFocus(resetCycle: true)
            return
        }
        isPaused.toggle()
        if isPaused {
            // Immediately stop timer AND silence any playing sound
            stopTicker()
            SoundEngine.shared.stop()
            endNoAppNap()
            if phase == .microBreak {
                onMicroBreakEnd?()
            }
        } else {
            lastTickDate = Date()
            beginNoAppNap()
            startTicker()
            if phase == .microBreak {
                onMicroBreakStart?()
            }
        }
        onStatusChanged?()
    }

    /// Explicitly ends the current session, saving any focused time >= 10s to statistics.
    func endSession(saveRecord: Bool = true) {
        let wasMicro = (phase == .microBreak)
        stopTicker()
        SoundEngine.shared.stop()
        endNoAppNap()

        if saveRecord {
            flushCurrentFocusRecord(completed: false)
        } else {
            currentSessionStartDate = nil
            currentSessionFocusSeconds = 0
        }

        phase = .idle
        isPaused = false
        cycleNumber = 1
        microBreakCount = 0
        focusRemaining = totalFocusSeconds
        microBreakRemaining = totalMicroBreakSeconds
        longBreakRemaining = totalLongBreakSeconds
        progress = 0
        if wasMicro {
            onMicroBreakEnd?()
        }
        onStatusChanged?()
    }

    func flushOnTerminate() {
        flushCurrentFocusRecord(completed: false)
    }

    func skipMicroBreak() {
        guard phase == .microBreak else { return }
        SoundEngine.shared.stop()
        finishMicroBreak(playSound: false)
    }

    func skipLongBreak() {
        guard phase == .longBreak else { return }
        SoundEngine.shared.stop()
        if settings.autoStartNextCycle {
            cycleNumber += 1
            startFocus(resetCycle: false)
        } else {
            endSession(saveRecord: false)
        }
    }

    func startNextCycleNow() {
        SoundEngine.shared.stop()
        cycleNumber += 1
        startFocus(resetCycle: false)
    }

    func triggerMicroBreakNow() {
        guard phase == .focusing && !isPaused else { return }
        enterMicroBreak()
    }

    func setPreviewState(
        phase: AppPhase,
        isPaused: Bool = false,
        cycleNumber: Int = 1,
        microBreakCount: Int = 0,
        focusRemaining: TimeInterval? = nil,
        microBreakRemaining: TimeInterval? = nil,
        longBreakRemaining: TimeInterval? = nil
    ) {
        stopTicker()
        self.phase = phase
        self.isPaused = isPaused
        self.cycleNumber = cycleNumber
        self.microBreakCount = microBreakCount
        if let f = focusRemaining { self.focusRemaining = f }
        if let m = microBreakRemaining { self.microBreakRemaining = m }
        if let l = longBreakRemaining { self.longBreakRemaining = l }
        updateProgress()
    }

    // MARK: - Internal Scheduling

    private func flushCurrentFocusRecord(completed: Bool) {
        let secs = Int(round(currentSessionFocusSeconds))
        if secs >= 10, let start = currentSessionStartDate {
            statsStore.addRecord(
                startDate: start,
                endDate: Date(),
                focusSeconds: secs,
                microBreakCount: microBreakCount,
                completedCycle: completed
            )
        }
        currentSessionStartDate = nil
        currentSessionFocusSeconds = 0
    }

    private func scheduleNextRandomChime() {
        let minS = settings.minIntervalSeconds
        let maxS = max(minS, settings.maxIntervalSeconds)
        let randomSec = Int.random(in: minS...maxS)
        nextChimeCountdown = TimeInterval(randomSec)
    }

    private func startTicker() {
        stopTicker()
        lastTickDate = Date()
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTicker() {
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
    }

    private func tick() {
        guard !isPaused, phase != .idle, timer != nil else { return }
        let now = Date()
        let dt = lastTickDate.map { now.timeIntervalSince($0) } ?? 0.2
        lastTickDate = now
        let clampedDt = min(max(dt, 0), 5.0)

        switch phase {
        case .focusing:
            focusRemaining -= clampedDt
            nextChimeCountdown -= clampedDt
            currentSessionFocusSeconds += clampedDt

            if focusRemaining <= 0 {
                focusRemaining = 0
                enterLongBreak()
            } else if nextChimeCountdown <= 0 {
                // Avoid triggering a micro-break right before the focus session ends
                let minBuffer: TimeInterval = settings.isDemoMode ? 4 : 15
                if focusRemaining > minBuffer {
                    enterMicroBreak()
                } else {
                    nextChimeCountdown = focusRemaining + 10
                }
            }

        case .microBreak:
            microBreakRemaining -= clampedDt
            if microBreakRemaining <= 0 {
                microBreakRemaining = 0
                finishMicroBreak(playSound: true)
            }

        case .longBreak:
            longBreakRemaining -= clampedDt
            if longBreakRemaining <= 0 {
                longBreakRemaining = 0
                finishLongBreak()
            }

        case .idle:
            break
        }

        updateProgress()
        onStatusChanged?()
    }

    private func enterMicroBreak() {
        guard !isPaused else { return }
        phase = .microBreak
        microBreakRemaining = totalMicroBreakSeconds
        updateProgress()
        SoundEngine.shared.play(
            cue: .microBreakStart,
            theme: settings.soundTheme,
            volume: settings.soundVolume
        )
        onMicroBreakStart?()
        onStatusChanged?()
    }

    private func finishMicroBreak(playSound: Bool) {
        microBreakCount += 1
        phase = .focusing
        scheduleNextRandomChime()
        updateProgress()
        if playSound && !isPaused {
            SoundEngine.shared.play(
                cue: .microBreakEnd,
                theme: settings.soundTheme,
                volume: settings.soundVolume
            )
        }
        onMicroBreakEnd?()
        onStatusChanged?()
    }

    private func enterLongBreak() {
        guard !isPaused else { return }
        flushCurrentFocusRecord(completed: true)
        phase = .longBreak
        longBreakRemaining = totalLongBreakSeconds
        updateProgress()
        SoundEngine.shared.play(
            cue: .phaseComplete,
            theme: settings.soundTheme,
            volume: settings.soundVolume
        )
        onStatusChanged?()
    }

    private func finishLongBreak() {
        guard !isPaused else { return }
        SoundEngine.shared.play(
            cue: .phaseComplete,
            theme: settings.soundTheme,
            volume: settings.soundVolume
        )
        if settings.autoStartNextCycle {
            cycleNumber += 1
            startFocus(resetCycle: false, stopAudio: false)
        } else {
            stopTicker()
            endNoAppNap()
            phase = .idle
            isPaused = false
            cycleNumber = 1
            microBreakCount = 0
            focusRemaining = totalFocusSeconds
            longBreakRemaining = totalLongBreakSeconds
            progress = 0
            onStatusChanged?()
        }
    }

    private func updateProgress() {
        switch phase {
        case .idle:
            progress = 0
        case .focusing:
            let total = max(1, totalFocusSeconds)
            progress = max(0, min(1, 1.0 - focusRemaining / total))
        case .microBreak:
            let total = max(1, totalMicroBreakSeconds)
            progress = max(0, min(1, 1.0 - microBreakRemaining / total))
        case .longBreak:
            let total = max(1, totalLongBreakSeconds)
            progress = max(0, min(1, 1.0 - longBreakRemaining / total))
        }
    }

    private func beginNoAppNap() {
        if activityToken == nil {
            activityToken = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                reason: "Active FocusChime random interval timer"
            )
        }
    }

    private func endNoAppNap() {
        if let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }
    }
}
