import SwiftUI

struct ContentView: View {
    @ObservedObject var manager: FocusTimerManager
    @ObservedObject var settings: FocusSettings
    @ObservedObject var statsStore: FocusStatsStore

    @State private var showSettings = false
    @State private var showStats = false
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.top, 34)
                .padding(.horizontal, 18)

            Spacer(minLength: 14)

            timerRing

            Spacer(minLength: 16)

            infoChip

            Spacer(minLength: 18)

            controlButtons
                .padding(.bottom, 22)
        }
        .frame(width: 344, height: 478)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(settings: settings, manager: manager)
        }
        .sheet(isPresented: $showStats) {
            StatsSheetView(statsStore: statsStore)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 7) {
            HStack(spacing: 6) {
                Circle()
                    .fill(manager.phase.accentColor)
                    .frame(width: 7, height: 7)
                    .opacity(manager.phase == .focusing && !manager.isPaused ? (pulse ? 1.0 : 0.35) : 1.0)

                Text(statusBadgeText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(manager.phase.accentColor.opacity(0.12), in: Capsule())

            if manager.phase != .idle || manager.cycleNumber > 1 {
                Text("第 \(manager.cycleNumber) 轮")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.05), in: Capsule())
            }

            Spacer()

            Button {
                showStats = true
            } label: {
                Image(systemName: "chart.bar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.04), in: Circle())
            }
            .buttonStyle(.plain)
            .help("专注统计记录")

            Button {
                settings.isAlwaysOnTop.toggle()
            } label: {
                Image(systemName: settings.isAlwaysOnTop ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(settings.isAlwaysOnTop ? manager.phase.accentColor : .secondary)
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(settings.isAlwaysOnTop ? 0.09 : 0.04), in: Circle())
            }
            .buttonStyle(.plain)
            .help(settings.isAlwaysOnTop ? "取消窗口置顶" : "窗口置顶")

            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.04), in: Circle())
            }
            .buttonStyle(.plain)
            .help("参数与提示音设置")
        }
    }

    private var statusBadgeText: String {
        if manager.isPaused {
            return "\(manager.phase.title) · 已暂停"
        }
        return manager.phase.title
    }

    // MARK: - Center Ring

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.07), lineWidth: 7)

            Circle()
                .trim(from: 0, to: manager.phase == .idle ? 0 : max(0.004, manager.progress))
                .stroke(
                    AngularGradient(
                        colors: [
                            manager.phase.accentColor.opacity(0.65),
                            manager.phase.accentColor
                        ],
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: manager.progress)

            VStack(spacing: 6) {
                if manager.phase == .microBreak {
                    Text(manager.formattedMainTime)
                        .font(.system(size: 62, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(manager.phase.accentColor)

                    Text(manager.isPaused ? "微歇已暂停" : "秒 · 请闭眼放空")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(manager.formattedMainTime)
                        .font(.system(size: 50, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)

                    Text(ringSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 220, height: 220)
    }

    private var ringSubtitle: String {
        switch manager.phase {
        case .idle:
            return "随机提示 · 闭眼微歇"
        case .focusing:
            return manager.isPaused ? "已暂停 · 提示音已静音" : "提示音将在随机时刻响起"
        case .microBreak:
            return "闭眼休息，听音恢复"
        case .longBreak:
            return manager.isPaused ? "大休息已暂停" : "离开屏幕，放松身心"
        }
    }

    // MARK: - Info Chip

    private var infoChip: some View {
        Group {
            switch manager.phase {
            case .idle:
                HStack(spacing: 12) {
                    miniStat(label: "随机间隔", value: settings.intervalSummary)
                    dividerLine
                    miniStat(label: "闭眼微歇", value: "\(settings.microBreakSeconds) 秒")
                    dividerLine
                    miniStat(label: "今日专注", value: FocusStatsStore.formatDuration(statsStore.todayFocusSeconds))
                }
                .onTapGesture {
                    showStats = true
                }
            case .focusing:
                HStack(spacing: 12) {
                    miniStat(label: "随机区间", value: settings.intervalSummary)
                    dividerLine
                    miniStat(label: "本轮微歇", value: "\(manager.microBreakCount) 次")
                    dividerLine
                    miniStat(label: "轮次循环", value: settings.autoStartNextCycle ? "自动续轮" : "单轮停止")
                }
            case .microBreak:
                Text("暂停手头工作 · 让大脑回放巩固记忆")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            case .longBreak:
                Text(settings.autoStartNextCycle ? "本轮专注已完成 · 休息后自动开始下一轮" : "本轮专注已完成 · 休息结束后自动停止")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func miniStat(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(width: 1, height: 22)
    }

    // MARK: - Control Buttons

    private var controlButtons: some View {
        VStack(spacing: 10) {
            if manager.phase == .idle {
                Button {
                    manager.startFocus(resetCycle: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("开始专注")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 196, height: 42)
                    .background(manager.phase.accentColor, in: Capsule())
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 10) {
                    Button {
                        manager.togglePause()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: manager.isPaused ? "play.fill" : "pause.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text(manager.isPaused ? "继续" : "暂停")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(width: 126, height: 42)
                        .background(manager.phase.accentColor, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        manager.endSession(saveRecord: true)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text("结束")
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(.primary.opacity(0.85))
                        .frame(width: 96, height: 42)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("结束本次专注并保存已专注时长到统计记录")
                }
            }

            // Contextual secondary action
            if manager.phase == .microBreak {
                Button {
                    manager.skipMicroBreak()
                } label: {
                    Text("跳过本次微歇")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } else if manager.phase == .longBreak {
                Button {
                    manager.startNextCycleNow()
                } label: {
                    Text("跳过休息，立刻开始下一轮")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } else if manager.phase == .focusing && !manager.isPaused {
                Button {
                    manager.triggerMicroBreakNow()
                } label: {
                    Text("立即体验一次微歇")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            } else {
                Text(" ")
                    .font(.system(size: 11))
            }
        }
    }
}

// MARK: - Settings Sheet

struct SettingsSheetView: View {
    @ObservedObject var settings: FocusSettings
    @ObservedObject var manager: FocusTimerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("专注与提示音设置")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("完成") {
                    SoundEngine.shared.stop()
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
                    // Presets
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("快捷方案")
                        HStack(spacing: 8) {
                            ForEach(TimerPreset.allCases) { preset in
                                Button {
                                    settings.applyPreset(preset)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(preset.title)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.primary)
                                        Text(presetShortDesc(preset))
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                    .padding(9)
                                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    // Timing controls
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            sectionHeader("时间节奏")
                            Spacer()
                            if settings.isDemoMode {
                                Text("当前为快速体验（秒级）")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.orange)
                            }
                        }

                        if settings.isDemoMode {
                            stepperRow(
                                title: "随机最短间隔",
                                valueText: "\(settings.minIntervalSeconds) 秒",
                                value: $settings.minIntervalSeconds,
                                range: 5...60,
                                step: 1
                            )
                            stepperRow(
                                title: "随机最长间隔",
                                valueText: "\(settings.maxIntervalSeconds) 秒",
                                value: $settings.maxIntervalSeconds,
                                range: settings.minIntervalSeconds...120,
                                step: 1
                            )
                        } else {
                            stepperRow(
                                title: "随机最短间隔",
                                valueText: "\(settings.minIntervalMinutes) 分钟",
                                value: Binding(
                                    get: { settings.minIntervalMinutes },
                                    set: { settings.minIntervalMinutes = $0 }
                                ),
                                range: 1...30,
                                step: 1
                            )
                            stepperRow(
                                title: "随机最长间隔",
                                valueText: "\(settings.maxIntervalMinutes) 分钟",
                                value: Binding(
                                    get: { settings.maxIntervalMinutes },
                                    set: { settings.maxIntervalMinutes = $0 }
                                ),
                                range: settings.minIntervalMinutes...45,
                                step: 1
                            )
                        }

                        stepperRow(
                            title: "闭眼微歇时长",
                            valueText: "\(settings.microBreakSeconds) 秒",
                            value: $settings.microBreakSeconds,
                            range: 5...60,
                            step: 1
                        )

                        stepperRow(
                            title: "单轮专注时长",
                            valueText: "\(settings.focusDurationMinutes) 分钟",
                            value: $settings.focusDurationMinutes,
                            range: 1...180,
                            step: 5
                        )

                        stepperRow(
                            title: "大休息时长",
                            valueText: "\(settings.longBreakMinutes) 分钟",
                            value: $settings.longBreakMinutes,
                            range: 1...60,
                            step: 5
                        )
                    }

                    // Cycle behavior (prominent explicit choice)
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("一轮结束后是否继续第二轮")

                        Picker("一轮结束后", selection: $settings.autoStartNextCycle) {
                            Text("自动开始下一轮").tag(true)
                            Text("本轮结束后停止").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Text(
                            settings.autoStartNextCycle
                                ? "完成「专注 + 大休息」后，将自动进入第 2 轮、第 3 轮循环。"
                                : "完成本轮「专注 + 大休息」后将自动停止，等待你手动开始下一轮。"
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    }

                    // Sound
                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader("轻柔提示音")

                        Picker("音色", selection: $settings.soundTheme) {
                            ForEach(SoundTheme.allCases) { theme in
                                Text(theme.displayName).tag(theme)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        HStack(spacing: 10) {
                            Image(systemName: "speaker.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Slider(value: $settings.soundVolume, in: 0...1)
                            Image(systemName: "speaker.wave.3.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 8) {
                            Button("试听·开始微歇") {
                                SoundEngine.shared.play(
                                    cue: .microBreakStart,
                                    theme: settings.soundTheme,
                                    volume: settings.soundVolume
                                )
                            }
                            .controlSize(.small)

                            Button("试听·微歇结束") {
                                SoundEngine.shared.play(
                                    cue: .microBreakEnd,
                                    theme: settings.soundTheme,
                                    volume: settings.soundVolume
                                )
                            }
                            .controlSize(.small)

                            Button("试听·轮次完成") {
                                SoundEngine.shared.play(
                                    cue: .phaseComplete,
                                    theme: settings.soundTheme,
                                    volume: settings.soundVolume
                                )
                            }
                            .controlSize(.small)
                        }
                    }

                    // HUD option
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("提醒外观")
                        Toggle("微歇时在屏幕顶部显示轻浮窗（不抢输入焦点）", isOn: $settings.showFloatingHUD)
                            .font(.system(size: 12))
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 400, height: 540)
    }

    private func presetShortDesc(_ preset: TimerPreset) -> String {
        switch preset {
        case .classic: return "3-5分 · 10秒 · 90/20"
        case .deepWork: return "8-15分 · 15秒 · 90/20"
        case .quickDemo: return "12-20秒 · 5秒微歇"
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
    }

    private func stepperRow(
        title: String,
        valueText: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int
    ) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
            Spacer()
            Text(valueText)
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 58, alignment: .trailing)
            Stepper("", value: value, in: range, step: step)
                .labelsHidden()
        }
    }
}
