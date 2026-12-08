import Foundation
import AVFoundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private var activePlayer: AVAudioPlayer?
    private var cache: [String: Data] = [:]

    private init() {}

    func play(cue: SoundCue, theme: SoundTheme, volume: Double) {
        stop()

        let clampedVol = Float(max(0.0, min(1.0, volume)))
        guard clampedVol > 0.005 else { return }

        let key = "\(theme.rawValue)_\(cueKey(cue))"
        let wavData: Data
        if let cached = cache[key] {
            wavData = cached
        } else {
            wavData = synthesizeStereoWAV(cue: cue, theme: theme)
            cache[key] = wavData
        }

        do {
            let player = try AVAudioPlayer(data: wavData)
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

    private struct SoftNote {
        let freq: Double
        let startTime: Double
        let duration: Double
        let attack: Double
        let decayRate: Double
        let amplitude: Double
        let pan: Double // -0.5 left to +0.5 right
        let pitchGlide: Double // e.g., -0.025 means starts 2.5% lower and gently rises
        let glideTime: Double
        let detuneHz: Double // gentle stereo shimmer
        let harmonics: [(ratio: Double, weight: Double, extraDecay: Double)]
    }

    private func synthesizeStereoWAV(cue: SoundCue, theme: SoundTheme) -> Data {
        let sampleRate: Double = 44100
        let notes: [SoftNote]

        switch theme {
        case .feltPiano:
            // Warm, velvety felt-damped piano harmonics (heavily rolled-off highs)
            let harm: [(Double, Double, Double)] = [
                (1.0, 1.0, 0.0),
                (2.0, 0.16, 1.4),
                (3.0, 0.035, 3.0)
            ]
            switch cue {
            case .microBreakStart:
                // Soft warm descending A4 -> E4 -> C4 ("close your eyes & rest")
                notes = [
                    SoftNote(freq: 440.00, startTime: 0.00, duration: 1.9, attack: 0.032, decayRate: 1.7, amplitude: 0.34, pan: -0.15, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.25, harmonics: harm),
                    SoftNote(freq: 329.63, startTime: 0.24, duration: 2.1, attack: 0.035, decayRate: 1.5, amplitude: 0.34, pan: 0.15, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.25, harmonics: harm),
                    SoftNote(freq: 261.63, startTime: 0.48, duration: 2.3, attack: 0.040, decayRate: 1.3, amplitude: 0.32, pan: 0.0, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.20, harmonics: harm)
                ]
            case .microBreakEnd:
                // Gentle warm ascending C4 -> G4 -> D5 ("gently resume")
                notes = [
                    SoftNote(freq: 261.63, startTime: 0.00, duration: 1.5, attack: 0.030, decayRate: 2.0, amplitude: 0.30, pan: -0.12, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.20, harmonics: harm),
                    SoftNote(freq: 392.00, startTime: 0.18, duration: 1.7, attack: 0.030, decayRate: 1.8, amplitude: 0.32, pan: 0.12, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.25, harmonics: harm),
                    SoftNote(freq: 587.33, startTime: 0.36, duration: 1.9, attack: 0.035, decayRate: 1.7, amplitude: 0.24, pan: 0.0, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.30, harmonics: harm)
                ]
            case .phaseComplete:
                // Lush warm Cmaj9 chord roll
                notes = [
                    SoftNote(freq: 261.63, startTime: 0.00, duration: 2.6, attack: 0.038, decayRate: 1.2, amplitude: 0.30, pan: -0.22, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.20, harmonics: harm),
                    SoftNote(freq: 392.00, startTime: 0.16, duration: 2.5, attack: 0.035, decayRate: 1.25, amplitude: 0.28, pan: -0.08, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.22, harmonics: harm),
                    SoftNote(freq: 493.88, startTime: 0.32, duration: 2.5, attack: 0.035, decayRate: 1.3, amplitude: 0.25, pan: 0.08, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.25, harmonics: harm),
                    SoftNote(freq: 587.33, startTime: 0.48, duration: 2.6, attack: 0.040, decayRate: 1.3, amplitude: 0.22, pan: 0.22, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.30, harmonics: harm)
                ]
            }

        case .windChime:
            // Airy, silky soft pentatonic chimes (warm register, never piercing)
            let harm: [(Double, Double, Double)] = [
                (1.0, 1.0, 0.0),
                (2.0, 0.12, 2.2),
                (3.0, 0.02, 4.5)
            ]
            switch cue {
            case .microBreakStart:
                notes = [
                    SoftNote(freq: 659.25, startTime: 0.00, duration: 1.9, attack: 0.045, decayRate: 1.8, amplitude: 0.28, pan: -0.22, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.45, harmonics: harm),
                    SoftNote(freq: 493.88, startTime: 0.28, duration: 2.2, attack: 0.050, decayRate: 1.5, amplitude: 0.30, pan: 0.22, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.40, harmonics: harm)
                ]
            case .microBreakEnd:
                notes = [
                    SoftNote(freq: 493.88, startTime: 0.00, duration: 1.4, attack: 0.040, decayRate: 2.1, amplitude: 0.26, pan: -0.18, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.35, harmonics: harm),
                    SoftNote(freq: 659.25, startTime: 0.18, duration: 1.7, attack: 0.045, decayRate: 1.9, amplitude: 0.26, pan: 0.18, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.45, harmonics: harm)
                ]
            case .phaseComplete:
                notes = [
                    SoftNote(freq: 493.88, startTime: 0.00, duration: 2.2, attack: 0.045, decayRate: 1.5, amplitude: 0.25, pan: -0.25, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.35, harmonics: harm),
                    SoftNote(freq: 587.33, startTime: 0.18, duration: 2.2, attack: 0.045, decayRate: 1.5, amplitude: 0.25, pan: -0.08, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.40, harmonics: harm),
                    SoftNote(freq: 659.25, startTime: 0.36, duration: 2.3, attack: 0.050, decayRate: 1.45, amplitude: 0.24, pan: 0.10, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.45, harmonics: harm),
                    SoftNote(freq: 739.99, startTime: 0.54, duration: 2.5, attack: 0.055, decayRate: 1.4, amplitude: 0.22, pan: 0.25, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.50, harmonics: harm)
                ]
            }

        case .waterDrop:
            // Serene soft water/kalimba droplets with gentle upward resonance glide
            let harm: [(Double, Double, Double)] = [
                (1.0, 1.0, 0.0),
                (2.0, 0.08, 3.5)
            ]
            switch cue {
            case .microBreakStart:
                notes = [
                    SoftNote(freq: 587.33, startTime: 0.00, duration: 1.4, attack: 0.025, decayRate: 2.6, amplitude: 0.32, pan: -0.18, pitchGlide: -0.025, glideTime: 0.045, detuneHz: 0.15, harmonics: harm),
                    SoftNote(freq: 440.00, startTime: 0.28, duration: 1.7, attack: 0.028, decayRate: 2.2, amplitude: 0.34, pan: 0.18, pitchGlide: -0.025, glideTime: 0.050, detuneHz: 0.15, harmonics: harm)
                ]
            case .microBreakEnd:
                notes = [
                    SoftNote(freq: 440.00, startTime: 0.00, duration: 1.3, attack: 0.025, decayRate: 2.7, amplitude: 0.30, pan: -0.15, pitchGlide: -0.025, glideTime: 0.040, detuneHz: 0.15, harmonics: harm),
                    SoftNote(freq: 587.33, startTime: 0.20, duration: 1.5, attack: 0.028, decayRate: 2.4, amplitude: 0.30, pan: 0.15, pitchGlide: -0.025, glideTime: 0.045, detuneHz: 0.15, harmonics: harm)
                ]
            case .phaseComplete:
                notes = [
                    SoftNote(freq: 440.00, startTime: 0.00, duration: 1.7, attack: 0.025, decayRate: 2.2, amplitude: 0.30, pan: -0.22, pitchGlide: -0.025, glideTime: 0.045, detuneHz: 0.15, harmonics: harm),
                    SoftNote(freq: 587.33, startTime: 0.20, duration: 1.8, attack: 0.028, decayRate: 2.1, amplitude: 0.30, pan: 0.0, pitchGlide: -0.025, glideTime: 0.045, detuneHz: 0.15, harmonics: harm),
                    SoftNote(freq: 739.99, startTime: 0.40, duration: 2.0, attack: 0.030, decayRate: 2.0, amplitude: 0.26, pan: 0.22, pitchGlide: -0.020, glideTime: 0.045, detuneHz: 0.15, harmonics: harm)
                ]
            }

        case .singingBowl:
            // Deep, warm, soothing meditation bowl (low-mid fundamental, zero metallic harshness)
            let harm: [(Double, Double, Double)] = [
                (1.0, 1.0, 0.0),
                (1.5, 0.10, 1.2),
                (2.0, 0.08, 1.8)
            ]
            switch cue {
            case .microBreakStart:
                notes = [
                    SoftNote(freq: 288.0, startTime: 0.00, duration: 2.8, attack: 0.095, decayRate: 1.15, amplitude: 0.38, pan: 0.0, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.75, harmonics: harm)
                ]
            case .microBreakEnd:
                notes = [
                    SoftNote(freq: 384.0, startTime: 0.00, duration: 2.0, attack: 0.080, decayRate: 1.60, amplitude: 0.32, pan: 0.0, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.65, harmonics: harm)
                ]
            case .phaseComplete:
                notes = [
                    SoftNote(freq: 256.0, startTime: 0.00, duration: 3.0, attack: 0.100, decayRate: 1.05, amplitude: 0.34, pan: -0.15, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.60, harmonics: harm),
                    SoftNote(freq: 384.0, startTime: 0.38, duration: 2.8, attack: 0.095, decayRate: 1.15, amplitude: 0.28, pan: 0.15, pitchGlide: 0, glideTime: 0.01, detuneHz: 0.70, harmonics: harm)
                ]
            }
        }

        let reverbTailSeconds = 0.55
        let baseDuration = notes.map { $0.startTime + $0.duration }.max() ?? 1.0
        let totalSamples = Int(ceil((baseDuration + reverbTailSeconds) * sampleRate))

        var dryL = [Double](repeating: 0.0, count: totalSamples)
        var dryR = [Double](repeating: 0.0, count: totalSamples)

        for note in notes {
            let startIdx = Int(note.startTime * sampleRate)
            let count = Int(note.duration * sampleRate)
            let gainL = cos((note.pan + 0.5) * .pi * 0.5)
            let gainR = sin((note.pan + 0.5) * .pi * 0.5)

            var phaseL = 0.0
            var phaseR = 0.0
            let dt = 1.0 / sampleRate

            for i in 0..<count {
                let idx = startIdx + i
                if idx >= totalSamples { break }
                let t = Double(i) * dt

                // Raised-cosine smooth attack -> zero click
                let attackEnv: Double
                if t < note.attack {
                    attackEnv = 0.5 * (1.0 - cos(.pi * t / note.attack))
                } else {
                    attackEnv = 1.0
                }

                // Gentle pitch glide if enabled
                let freqNow: Double
                if note.pitchGlide != 0 {
                    let g = exp(-t / max(0.005, note.glideTime))
                    freqNow = note.freq * (1.0 + note.pitchGlide * g)
                } else {
                    freqNow = note.freq
                }

                phaseL += 2.0 * .pi * (freqNow - note.detuneHz * 0.5) * dt
                phaseR += 2.0 * .pi * (freqNow + note.detuneHz * 0.5) * dt

                var sampleL = 0.0
                var sampleR = 0.0
                for h in note.harmonics {
                    let hEnv = exp(-(note.decayRate + h.extraDecay) * t)
                    sampleL += sin(phaseL * h.ratio) * h.weight * hEnv
                    sampleR += sin(phaseR * h.ratio) * h.weight * hEnv
                }

                let env = attackEnv * note.amplitude
                dryL[idx] += sampleL * env * gainL
                dryR[idx] += sampleR * env * gainR
            }
        }

        // Add subtle warm stereo ambient reverb (diffused multi-tap + gentle low-pass)
        var outL = dryL
        var outR = dryR
        let taps: [(delaySec: Double, gainSame: Double, gainCross: Double)] = [
            (0.085, 0.10, 0.16),
            (0.175, 0.12, 0.08),
            (0.295, 0.06, 0.09),
            (0.420, 0.05, 0.04)
        ]

        var wetL = [Double](repeating: 0.0, count: totalSamples)
        var wetR = [Double](repeating: 0.0, count: totalSamples)
        for tap in taps {
            let offset = Int(tap.delaySec * sampleRate)
            if offset >= totalSamples { continue }
            for i in offset..<totalSamples {
                wetL[i] += dryL[i - offset] * tap.gainSame + dryR[i - offset] * tap.gainCross
                wetR[i] += dryR[i - offset] * tap.gainSame + dryL[i - offset] * tap.gainCross
            }
        }

        // One-pole low-pass filter on reverb wet signal for silky warmth
        var lpL = 0.0
        var lpR = 0.0
        let alpha = 0.22
        for i in 0..<totalSamples {
            lpL += alpha * (wetL[i] - lpL)
            lpR += alpha * (wetR[i] - lpR)
            outL[i] += lpL
            outR[i] += lpR
        }

        // Smooth fade-out at end of buffer to guarantee zero tail click
        let fadeSamples = min(Int(0.18 * sampleRate), totalSamples / 4)
        if fadeSamples > 0 {
            for i in 0..<fadeSamples {
                let idx = totalSamples - fadeSamples + i
                let factor = 0.5 * (1.0 + cos(.pi * Double(i) / Double(fadeSamples)))
                outL[idx] *= factor
                outR[idx] *= factor
            }
        }

        // Gentle peak normalization with generous soft headroom (max 0.58)
        var peak = 0.0
        for i in 0..<totalSamples {
            peak = max(peak, abs(outL[i]), abs(outR[i]))
        }
        let targetPeak = 0.56
        if peak > targetPeak {
            let scale = targetPeak / peak
            for i in 0..<totalSamples {
                outL[i] *= scale
                outR[i] *= scale
            }
        }

        return encodeStereoPCM16WAV(left: outL, right: outR, sampleRate: Int(sampleRate))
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
