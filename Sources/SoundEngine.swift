import Foundation
import AVFoundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private var activePlayer: AVAudioPlayer?
    private var cache: [String: Data] = [:]

    private static let dlsBankURL = URL(
        fileURLWithPath: "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls"
    )

    private init() {}

    func play(cue: SoundCue, theme: SoundTheme, volume: Double) {
        stop()

        let clampedVol = Float(max(0.0, min(1.0, volume)))
        guard clampedVol > 0.005 else { return }

        let key = "\(theme.rawValue)_\(cueKey(cue))"
        let audioData: Data
        if let cached = cache[key] {
            audioData = cached
        } else if let rendered = renderRealInstrumentWAV(cue: cue, theme: theme) {
            cache[key] = rendered
            audioData = rendered
        } else if let fallback = loadSystemGentleTone(cue: cue) {
            cache[key] = fallback
            audioData = fallback
        } else {
            return
        }

        do {
            let player = try AVAudioPlayer(data: audioData)
            player.volume = clampedVol
            player.prepareToPlay()
            player.play()
            self.activePlayer = player
        } catch {
            self.activePlayer = nil
        }
    }

    func stop() {
        activePlayer?.stop()
        activePlayer = nil
    }

    private func cueKey(_ cue: SoundCue) -> String {
        switch cue {
        case .microBreakStart: return "start"
        case .microBreakEnd: return "end"
        case .phaseComplete: return "complete"
        }
    }

    // MARK: - Real Sampled Instrument Rendering (macOS built-in GS DLS SoundBank + Hall Reverb)

    private struct MidiEvent {
        let note: UInt8
        let startTime: Double
        let holdDuration: Double
        let velocity: UInt8
    }

    private func gmProgram(for theme: SoundTheme) -> UInt8 {
        switch theme {
        case .electricPiano: return 4   // Rhodes Electric Piano 1
        case .harp:          return 46  // Orchestral Harp
        case .celesta:       return 8   // Celesta (delicate music-box tone)
        case .nylonGuitar:   return 24  // Acoustic Guitar (Nylon)
        }
    }

    private func reverbWetMix(for theme: SoundTheme) -> Float {
        switch theme {
        case .electricPiano: return 28
        case .harp:          return 38
        case .celesta:       return 35
        case .nylonGuitar:   return 26
        }
    }

    private func musicalEvents(cue: SoundCue, theme: SoundTheme) -> [MidiEvent] {
        // Transpose slightly upward for Celesta so it shimmers delicately
        let shift: Int = (theme == .celesta) ? 12 : 0
        func n(_ midi: Int) -> UInt8 { UInt8(max(36, min(96, midi + shift))) }

        switch cue {
        case .microBreakStart:
            // Warm settling descending motif (E5 -> B4 -> G4 -> E4 or soft Fmaj7)
            switch theme {
            case .electricPiano:
                return [
                    MidiEvent(note: n(60), startTime: 0.00, holdDuration: 1.9, velocity: 54), // C4
                    MidiEvent(note: n(67), startTime: 0.05, holdDuration: 1.8, velocity: 56), // G4
                    MidiEvent(note: n(71), startTime: 0.14, holdDuration: 1.8, velocity: 58), // B4
                    MidiEvent(note: n(76), startTime: 0.24, holdDuration: 1.7, velocity: 54), // E5
                    MidiEvent(note: n(74), startTime: 0.58, holdDuration: 1.6, velocity: 48)  // D5 (soft sigh down)
                ]
            case .harp:
                return [
                    MidiEvent(note: n(76), startTime: 0.00, holdDuration: 1.7, velocity: 62), // E5
                    MidiEvent(note: n(71), startTime: 0.14, holdDuration: 1.7, velocity: 58), // B4
                    MidiEvent(note: n(67), startTime: 0.28, holdDuration: 1.8, velocity: 56), // G4
                    MidiEvent(note: n(64), startTime: 0.42, holdDuration: 1.9, velocity: 54)  // E4
                ]
            case .celesta:
                return [
                    MidiEvent(note: n(69), startTime: 0.00, holdDuration: 1.5, velocity: 58), // A5
                    MidiEvent(note: n(64), startTime: 0.18, holdDuration: 1.6, velocity: 55), // E5
                    MidiEvent(note: n(60), startTime: 0.36, holdDuration: 1.8, velocity: 52)  // C5
                ]
            case .nylonGuitar:
                return [
                    MidiEvent(note: n(60), startTime: 0.00, holdDuration: 1.8, velocity: 58), // C4
                    MidiEvent(note: n(64), startTime: 0.11, holdDuration: 1.7, velocity: 56), // E4
                    MidiEvent(note: n(67), startTime: 0.22, holdDuration: 1.7, velocity: 58), // G4
                    MidiEvent(note: n(71), startTime: 0.33, holdDuration: 1.7, velocity: 54)  // B4
                ]
            }

        case .microBreakEnd:
            // Light, uplifting ascending 3-note prompt ("open eyes & resume")
            return [
                MidiEvent(note: n(60), startTime: 0.00, holdDuration: 1.3, velocity: 54), // C4
                MidiEvent(note: n(67), startTime: 0.14, holdDuration: 1.4, velocity: 58), // G4
                MidiEvent(note: n(72), startTime: 0.28, holdDuration: 1.5, velocity: 56)  // C5
            ]

        case .phaseComplete:
            // Lush, serene Cmaj9 resolving arpeggio
            return [
                MidiEvent(note: n(60), startTime: 0.00, holdDuration: 2.3, velocity: 56), // C4
                MidiEvent(note: n(64), startTime: 0.12, holdDuration: 2.2, velocity: 56), // E4
                MidiEvent(note: n(67), startTime: 0.24, holdDuration: 2.2, velocity: 58), // G4
                MidiEvent(note: n(71), startTime: 0.36, holdDuration: 2.1, velocity: 58), // B4
                MidiEvent(note: n(74), startTime: 0.48, holdDuration: 2.1, velocity: 56), // D5
                MidiEvent(note: n(79), startTime: 0.62, holdDuration: 2.2, velocity: 52)  // G5
            ]
        }
    }

    private func renderRealInstrumentWAV(cue: SoundCue, theme: SoundTheme) -> Data? {
        guard FileManager.default.fileExists(atPath: Self.dlsBankURL.path) else {
            return nil
        }

        let sampleRate: Double = 44100
        let engine = AVAudioEngine()
        let sampler = AVAudioUnitSampler()
        let reverb = AVAudioUnitReverb()
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = reverbWetMix(for: theme)

        engine.attach(sampler)
        engine.attach(reverb)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return nil
        }
        engine.connect(sampler, to: reverb, format: format)
        engine.connect(reverb, to: engine.mainMixerNode, format: format)

        do {
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
            try engine.start()
            try sampler.loadSoundBankInstrument(
                at: Self.dlsBankURL,
                program: gmProgram(for: theme),
                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
                bankLSB: UInt8(kAUSampler_DefaultBankLSB)
            )
        } catch {
            engine.stop()
            return nil
        }

        let events = musicalEvents(cue: cue, theme: theme)
        let tailSeconds = 1.15
        let maxEnd = events.map { $0.startTime + $0.holdDuration }.max() ?? 1.8
        let totalSeconds = maxEnd + tailSeconds
        let totalFrames = AVAudioFrameCount(ceil(totalSeconds * sampleRate))

        // Build sorted note-on and note-off schedule
        struct Action {
            let time: Double
            let isOn: Bool
            let note: UInt8
            let velocity: UInt8
        }
        var schedule: [Action] = []
        for e in events {
            schedule.append(Action(time: e.startTime, isOn: true, note: e.note, velocity: e.velocity))
            schedule.append(Action(time: e.startTime + e.holdDuration, isOn: false, note: e.note, velocity: 0))
        }
        schedule.sort { $0.time < $1.time }

        guard let renderBuf = AVAudioPCMBuffer(
            pcmFormat: engine.manualRenderingFormat,
            frameCapacity: engine.manualRenderingMaximumFrameCount
        ) else {
            engine.stop()
            return nil
        }

        var left = [Double]()
        var right = [Double]()
        left.reserveCapacity(Int(totalFrames))
        right.reserveCapacity(Int(totalFrames))

        var actionIdx = 0
        var renderedFrames: AVAudioFrameCount = 0
        let chunkFrames: AVAudioFrameCount = 256

        while renderedFrames < totalFrames {
            let nowSec = Double(renderedFrames) / sampleRate
            while actionIdx < schedule.count && schedule[actionIdx].time <= nowSec {
                let act = schedule[actionIdx]
                if act.isOn {
                    sampler.startNote(act.note, withVelocity: act.velocity, onChannel: 0)
                } else {
                    sampler.stopNote(act.note, onChannel: 0)
                }
                actionIdx += 1
            }

            let toRender = min(chunkFrames, totalFrames - renderedFrames)
            do {
                let status = try engine.renderOffline(toRender, to: renderBuf)
                guard status == .success,
                      let ch0 = renderBuf.floatChannelData?[0],
                      let ch1 = renderBuf.floatChannelData?[1] else {
                    break
                }
                let n = Int(renderBuf.frameLength)
                for i in 0..<n {
                    left.append(Double(ch0[i]))
                    right.append(Double(ch1[i]))
                }
                renderedFrames += renderBuf.frameLength
            } catch {
                break
            }
        }

        engine.stop()

        guard !left.isEmpty else { return nil }

        // Smooth fade-out at tail to eliminate any click
        let fadeSamples = min(Int(0.25 * sampleRate), left.count / 4)
        if fadeSamples > 0 {
            for i in 0..<fadeSamples {
                let idx = left.count - fadeSamples + i
                let factor = 0.5 * (1.0 + cos(.pi * Double(i) / Double(fadeSamples)))
                left[idx] *= factor
                right[idx] *= factor
            }
        }

        // Normalize to a comfortable, gentle loudness ceiling (0.64)
        var peak = 0.0
        for i in 0..<left.count {
            peak = max(peak, abs(left[i]), abs(right[i]))
        }
        if peak > 0.0001 {
            let scale = 0.64 / peak
            for i in 0..<left.count {
                left[i] *= scale
                right[i] *= scale
            }
        }

        return encodeStereoPCM16WAV(left: left, right: right, sampleRate: Int(sampleRate))
    }

    private func loadSystemGentleTone(cue: SoundCue) -> Data? {
        let base = "/System/Library/PrivateFrameworks/ToneLibrary.framework/Versions/A/Resources/AlertTones/Modern"
        let filename: String
        switch cue {
        case .microBreakStart: filename = "Aurora.m4r"
        case .microBreakEnd:   filename = "Circles.m4r"
        case .phaseComplete:   filename = "Chord.m4r"
        }
        return try? Data(contentsOf: URL(fileURLWithPath: "\(base)/\(filename)"))
    }

    private func encodeStereoPCM16WAV(left: [Double], right: [Double], sampleRate: Int) -> Data {
        let count = min(left.count, right.count)
        let numChannels: UInt16 = 2
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = numChannels * (bitsPerSample / 8)
        let dataSize: UInt32 = UInt32(count * Int(blockAlign))
        let chunkSize: UInt32 = 36 + dataSize

        var data = Data(capacity: 44 + Int(dataSize))

        func appendLE<T: FixedWidthInteger>(_ value: T) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendLE(chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendLE(UInt32(16))
        appendLE(UInt16(1)) // PCM
        appendLE(numChannels)
        appendLE(UInt32(sampleRate))
        appendLE(byteRate)
        appendLE(blockAlign)
        appendLE(bitsPerSample)
        data.append(contentsOf: "data".utf8)
        appendLE(dataSize)

        for i in 0..<count {
            let l = Int16(max(-0.98, min(0.98, left[i])) * 32767.0)
            let r = Int16(max(-0.98, min(0.98, right[i])) * 32767.0)
            appendLE(l)
            appendLE(r)
        }

        return data
    }
}
