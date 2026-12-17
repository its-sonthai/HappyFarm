import AVFoundation
import Foundation
import HappyFarmSpriteKit

public enum CozySoundEffect: Sendable, CaseIterable {
    case tap
    case plant
    case water
    case harvest
    case coin
    case craft
    case levelUp
    case error
    case animalHappy
    case buildThud
    case unlockFanfare
    case birdChirp
    case atmosphereShift
    case thunder
}

/// Lightweight, zero-dependency procedural cozy audio engine built on AVAudioEngine.
/// Synthesizes warm acoustic marimba/harp chimes, water bubbles, nature cues, and a
/// 16-second layered pastoral acoustic guitar + kalimba loop, respecting `.ambient` mixing
/// and degrading gracefully on headless CI environments.
@MainActor
public final class CozyAudioService {
    public static let shared = CozyAudioService()

    public var bgmVolume: Float = 0.45 {
        didSet {
            let clamped = min(1.0, max(0.0, bgmVolume))
            if clamped != bgmVolume {
                bgmVolume = clamped
                return
            }
            bgmPlayer.volume = clamped * 0.16
            if clamped <= 0.001 {
                if bgmPlayer.isPlaying { bgmPlayer.pause() }
            } else if !isPausedForBackground {
                startBGMIfReady()
            }
        }
    }

    public var sfxVolume: Float = 0.80 {
        didSet {
            let clamped = min(1.0, max(0.0, sfxVolume))
            if clamped != sfxVolume {
                sfxVolume = clamped
                return
            }
            sfxPlayer.volume = clamped * 0.36
        }
    }

    private let engine = AVAudioEngine()
    private let sfxPlayer = AVAudioPlayerNode()
    private let bgmPlayer = AVAudioPlayerNode()
    private let rainPlayer = AVAudioPlayerNode()
    private let windPlayer = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100
    private var audioFormat: AVAudioFormat?
    private var sfxBuffers: [CozySoundEffect: AVAudioPCMBuffer] = [:]
    private var bgmBuffer: AVAudioPCMBuffer?
    private var rainLoopBuffer: AVAudioPCMBuffer?
    private var windLoopBuffer: AVAudioPCMBuffer?
    private var isEngineConfigured = false
    private var isEngineUnavailable = false
    private var isPausedForBackground = false

    public private(set) var activeRainAudioVolume: Float = 0.0
    public private(set) var activeWindAudioVolume: Float = 0.0
    private var lastWeather: FarmWeather = .sunny
    private var lastIntensity: FarmWeatherIntensity = .medium
    private var lastAmbientEnabled: Bool = true
    private var lastRainEnabled: Bool = true
    private var lastWindEnabled: Bool = true

    public init() {}

    public func play(_ effect: CozySoundEffect) {
        guard sfxVolume > 0.001, !isPausedForBackground else { return }
        guard ensureEngineStarted() else { return }
        guard let buffer = sfxBuffers[effect] else { return }

        sfxPlayer.volume = sfxVolume * 0.36
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !sfxPlayer.isPlaying {
            sfxPlayer.play()
        }
    }

    public func startBGMIfReady() {
        guard bgmVolume > 0.001, !isPausedForBackground else { return }
        guard ensureEngineStarted(), let bgmBuffer else { return }

        bgmPlayer.volume = bgmVolume * 0.16
        if !bgmPlayer.isPlaying {
            bgmPlayer.stop()
            bgmPlayer.scheduleBuffer(bgmBuffer, at: nil, options: .loops, completionHandler: nil)
            bgmPlayer.play()
        }
    }

    public func updateWeatherAmbience(
        weather: FarmWeather,
        intensity: FarmWeatherIntensity,
        ambientEnabled: Bool,
        rainEnabled: Bool,
        windEnabled: Bool
    ) {
        lastWeather = weather
        lastIntensity = intensity
        lastAmbientEnabled = ambientEnabled
        lastRainEnabled = rainEnabled
        lastWindEnabled = windEnabled

        let rainTarget: Float = {
            guard ambientEnabled, rainEnabled, sfxVolume > 0.001, !isPausedForBackground else { return 0.0 }
            let base: Float
            switch weather {
            case .rainy: base = 0.055
            case .heavyRain: base = 0.088
            case .storm: base = 0.115
            default: base = 0.0
            }
            return min(0.15, base * intensity.audioMultiplier * sfxVolume)
        }()

        let windTarget: Float = {
            guard ambientEnabled, windEnabled, sfxVolume > 0.001, !isPausedForBackground else { return 0.0 }
            let base: Float
            switch weather {
            case .cloudy: base = 0.022
            case .foggy: base = 0.026
            case .heavyRain: base = 0.032
            case .storm: base = 0.062
            default: base = 0.0 // Sunny & Snowy remain peaceful and quiet (zero rain/static hiss!)
            }
            return min(0.09, base * intensity.audioMultiplier * sfxVolume)
        }()

        activeRainAudioVolume = rainTarget
        activeWindAudioVolume = windTarget

        guard ensureEngineStarted() else { return }

        rainPlayer.volume = rainTarget
        if rainTarget > 0.001, let rainLoopBuffer {
            if !rainPlayer.isPlaying {
                rainPlayer.stop()
                rainPlayer.scheduleBuffer(rainLoopBuffer, at: nil, options: .loops, completionHandler: nil)
                rainPlayer.play()
            }
        } else if rainPlayer.isPlaying {
            rainPlayer.pause()
        }

        windPlayer.volume = windTarget
        if windTarget > 0.001, let windLoopBuffer {
            if !windPlayer.isPlaying {
                windPlayer.stop()
                windPlayer.scheduleBuffer(windLoopBuffer, at: nil, options: .loops, completionHandler: nil)
                windPlayer.play()
            }
        } else if windPlayer.isPlaying {
            windPlayer.pause()
        }
    }

    public func pauseForBackground() {
        isPausedForBackground = true
        if bgmPlayer.isPlaying { bgmPlayer.pause() }
        if sfxPlayer.isPlaying { sfxPlayer.pause() }
        if rainPlayer.isPlaying { rainPlayer.pause() }
        if windPlayer.isPlaying { windPlayer.pause() }
        if engine.isRunning { engine.pause() }
    }

    public func resumeFromBackground() {
        isPausedForBackground = false
        guard isEngineConfigured, !isEngineUnavailable else { return }
        do {
            try engine.start()
            if bgmVolume > 0.001 {
                startBGMIfReady()
            }
            updateWeatherAmbience(
                weather: lastWeather,
                intensity: lastIntensity,
                ambientEnabled: lastAmbientEnabled,
                rainEnabled: lastRainEnabled,
                windEnabled: lastWindEnabled
            )
        } catch {
            // Gracefully ignore when audio hardware is unavailable
        }
    }

    // MARK: - Pure Testable PCM Synthesis Helpers

    /// Generates the synthesized PCM buffer for any sound effect (safe to call in headless tests).
    public func synthesizeEffectBuffer(for effect: CozySoundEffect) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }
        return makeBuffer(for: effect, format: format)
    }

    /// Generates the 16-second seamless layered pastoral acoustic BGM loop buffer.
    public func synthesizePastoralBGMBuffer() -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }
        return makePastoralLoopBuffer(format: format)
    }

    /// Generates the seamless procedural gentle rain ambience loop buffer.
    public func synthesizeRainLoopBuffer() -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }
        return makeGentleRainLoopBuffer(format: format)
    }

    /// Generates the seamless procedural soft meadow breeze loop buffer.
    public func synthesizeWindLoopBuffer() -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }
        return makeGentleWindLoopBuffer(format: format)
    }

    // MARK: - Engine Setup

    private func ensureEngineStarted() -> Bool {
        if isEngineUnavailable { return false }
        if isEngineConfigured {
            if !engine.isRunning {
                do {
                    try engine.start()
                } catch {
                    return false
                }
            }
            return true
        }

        // Skip starting real hardware audio engine inside automated XCTest runs
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            isEngineUnavailable = true
            return false
        }

        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            isEngineUnavailable = true
            return false
        }
        #endif

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            isEngineUnavailable = true
            return false
        }
        audioFormat = format

        engine.attach(sfxPlayer)
        engine.attach(bgmPlayer)
        engine.attach(rainPlayer)
        engine.attach(windPlayer)
        engine.connect(sfxPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(bgmPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(rainPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(windPlayer, to: engine.mainMixerNode, format: format)

        buildBuffers(format: format)

        do {
            engine.prepare()
            try engine.start()
            isEngineConfigured = true
            return true
        } catch {
            isEngineUnavailable = true
            return false
        }
    }

    private func buildBuffers(format: AVAudioFormat) {
        for effect in CozySoundEffect.allCases {
            sfxBuffers[effect] = makeBuffer(for: effect, format: format)
        }
        bgmBuffer = makePastoralLoopBuffer(format: format)
        rainLoopBuffer = makeGentleRainLoopBuffer(format: format)
        windLoopBuffer = makeGentleWindLoopBuffer(format: format)
    }

    private func makeBuffer(for effect: CozySoundEffect, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        switch effect {
        case .tap:
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 523.25, freqEnd: 540.0, start: 0.0, duration: 0.055, gain: 0.38, warmth: 0.20)
            ])
        case .plant:
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 220.0, freqEnd: 170.0, start: 0.0, duration: 0.06, gain: 0.30, warmth: 0.15),
                SynthNote(freqStart: 392.0, freqEnd: 392.0, start: 0.02, duration: 0.07, gain: 0.36, warmth: 0.25),
                SynthNote(freqStart: 523.25, freqEnd: 523.25, start: 0.06, duration: 0.09, gain: 0.42, warmth: 0.28)
            ])
        case .water:
            // Bubbly upward pitch-gliding droplets + airy shimmer
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 420.0, freqEnd: 740.0, start: 0.00, duration: 0.075, gain: 0.34, warmth: 0.12),
                SynthNote(freqStart: 560.0, freqEnd: 920.0, start: 0.055, duration: 0.085, gain: 0.36, warmth: 0.14),
                SynthNote(freqStart: 680.0, freqEnd: 1120.0, start: 0.115, duration: 0.095, gain: 0.32, warmth: 0.16)
            ])
        case .harvest:
            // Warm marimba pop + rising major-sixth sparkle chord
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 330.0, freqEnd: 440.0, start: 0.00, duration: 0.06, gain: 0.28, warmth: 0.20),
                SynthNote(freqStart: 523.25, freqEnd: 523.25, start: 0.02, duration: 0.11, gain: 0.42, warmth: 0.28),
                SynthNote(freqStart: 659.25, freqEnd: 659.25, start: 0.07, duration: 0.12, gain: 0.42, warmth: 0.28),
                SynthNote(freqStart: 880.00, freqEnd: 880.00, start: 0.12, duration: 0.18, gain: 0.44, warmth: 0.30)
            ])
        case .coin:
            // Crisp dual metallic bell chimes with bright overtone
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 1046.5, freqEnd: 1046.5, start: 0.00, duration: 0.09, gain: 0.38, warmth: 0.42),
                SynthNote(freqStart: 1318.5, freqEnd: 1318.5, start: 0.055, duration: 0.18, gain: 0.42, warmth: 0.45),
                SynthNote(freqStart: 2093.0, freqEnd: 2093.0, start: 0.055, duration: 0.12, gain: 0.16, warmth: 0.25)
            ])
        case .craft:
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 440.0, freqEnd: 440.0, start: 0.00, duration: 0.09, gain: 0.38, warmth: 0.25),
                SynthNote(freqStart: 554.37, freqEnd: 554.37, start: 0.05, duration: 0.10, gain: 0.38, warmth: 0.25),
                SynthNote(freqStart: 659.25, freqEnd: 659.25, start: 0.10, duration: 0.14, gain: 0.42, warmth: 0.28)
            ])
        case .levelUp:
            // Lush 6-note cozy harp arpeggio + warm fifth bass foundation
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 261.63, freqEnd: 261.63, start: 0.00, duration: 0.56, gain: 0.26, warmth: 0.18),
                SynthNote(freqStart: 392.00, freqEnd: 392.00, start: 0.00, duration: 0.52, gain: 0.20, warmth: 0.18),
                SynthNote(freqStart: 523.25, freqEnd: 523.25, start: 0.00, duration: 0.14, gain: 0.38, warmth: 0.30),
                SynthNote(freqStart: 659.25, freqEnd: 659.25, start: 0.07, duration: 0.14, gain: 0.40, warmth: 0.30),
                SynthNote(freqStart: 783.99, freqEnd: 783.99, start: 0.14, duration: 0.16, gain: 0.42, warmth: 0.32),
                SynthNote(freqStart: 1046.5, freqEnd: 1046.5, start: 0.21, duration: 0.22, gain: 0.44, warmth: 0.34),
                SynthNote(freqStart: 1318.5, freqEnd: 1318.5, start: 0.29, duration: 0.30, gain: 0.40, warmth: 0.36)
            ])
        case .error:
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 246.94, freqEnd: 233.0, start: 0.00, duration: 0.09, gain: 0.36, warmth: 0.18),
                SynthNote(freqStart: 196.00, freqEnd: 185.0, start: 0.07, duration: 0.13, gain: 0.36, warmth: 0.16)
            ])
        case .animalHappy:
            // Playful rising cheerful chirp-pop for feeding & petting animals
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 587.33, freqEnd: 783.99, start: 0.00, duration: 0.08, gain: 0.36, warmth: 0.20),
                SynthNote(freqStart: 783.99, freqEnd: 1046.5, start: 0.07, duration: 0.11, gain: 0.38, warmth: 0.22)
            ])
        case .buildThud:
            // Warm wooden construction thump + bright hammer chime
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 165.0, freqEnd: 105.0, start: 0.00, duration: 0.10, gain: 0.46, warmth: 0.15),
                SynthNote(freqStart: 392.0, freqEnd: 392.0, start: 0.05, duration: 0.09, gain: 0.32, warmth: 0.26),
                SynthNote(freqStart: 523.25, freqEnd: 523.25, start: 0.10, duration: 0.14, gain: 0.36, warmth: 0.28)
            ])
        case .unlockFanfare:
            // Joyful meadow expansion fanfare chord
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 392.00, freqEnd: 392.00, start: 0.00, duration: 0.16, gain: 0.36, warmth: 0.26),
                SynthNote(freqStart: 493.88, freqEnd: 493.88, start: 0.08, duration: 0.16, gain: 0.38, warmth: 0.28),
                SynthNote(freqStart: 587.33, freqEnd: 587.33, start: 0.16, duration: 0.18, gain: 0.40, warmth: 0.30),
                SynthNote(freqStart: 783.99, freqEnd: 783.99, start: 0.24, duration: 0.32, gain: 0.44, warmth: 0.34)
            ])
        case .birdChirp:
            // Soft pastoral songbird double trill
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 1560.0, freqEnd: 2120.0, start: 0.00, duration: 0.065, gain: 0.22, warmth: 0.10),
                SynthNote(freqStart: 1760.0, freqEnd: 2340.0, start: 0.085, duration: 0.075, gain: 0.20, warmth: 0.10)
            ])
        case .atmosphereShift:
            // Soft wind-chime shimmer when cycling time-of-day or weather
            return makeLayeredNotesBuffer(format: format, notes: [
                SynthNote(freqStart: 659.25, freqEnd: 659.25, start: 0.00, duration: 0.18, gain: 0.28, warmth: 0.32),
                SynthNote(freqStart: 987.77, freqEnd: 987.77, start: 0.06, duration: 0.22, gain: 0.26, warmth: 0.34),
                SynthNote(freqStart: 1318.5, freqEnd: 1318.5, start: 0.12, duration: 0.26, gain: 0.22, warmth: 0.36)
            ])
        case .thunder:
            return makeThunderBuffer(format: format)
        }
    }

    private func makeThunderBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let duration = 1.6
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        var seed: UInt64 = 0x517cc1b727220a95
        var lp1 = 0.0
        var lp2 = 0.0
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let white = (Double(Int64(bitPattern: seed)) / Double(Int64.max))
            lp1 = lp1 * 0.975 + white * 0.025
            lp2 = lp2 * 0.975 + lp1 * 0.025
            let rumble = sin(2.0 * Double.pi * (48.0 - t * 10.0) * t) * 0.22 + lp2 * 4.5
            let env = min(1.0, t / 0.08) * exp(-t * 1.9)
            samples[frame] = Float(tanh(rumble * env * 0.85)) * 0.48
        }
        return buffer
    }

    /// 3-stage cascaded warm raindrop ambience (velvety low-pass, zero harsh static hiss).
    private func makeGentleRainLoopBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let duration = 4.0
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        var seed: UInt64 = 0x6a09e667f3bcc908
        var lp1 = 0.0
        var lp2 = 0.0
        var lp3 = 0.0
        let edgeFrames = min(Int(sampleRate * 0.12), Int(frameCount) / 4)

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let white = (Double(Int64(bitPattern: seed)) / Double(Int64.max))
            // 3-pole warm low-pass strips harsh >2kHz static fizz
            lp1 = lp1 * 0.88 + white * 0.12
            lp2 = lp2 * 0.88 + lp1 * 0.12
            lp3 = lp3 * 0.86 + lp2 * 0.14

            let gentleSwell = 0.78 + 0.22 * sin(2.0 * Double.pi * 0.25 * t)
            var edge = 1.0
            if frame < edgeFrames {
                edge = Double(frame) / Double(edgeFrames)
            } else if frame > Int(frameCount) - edgeFrames {
                edge = Double(Int(frameCount) - frame) / Double(edgeFrames)
            }
            samples[frame] = Float(tanh(lp3 * 2.6 * gentleSwell * edge)) * 0.55
        }
        return buffer
    }

    /// 4-stage silky low-frequency meadow breeze (warm hollow whoosh, zero rain-like hiss).
    private func makeGentleWindLoopBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let duration = 5.0
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        var seed: UInt64 = 0x9e3779b97f4a7c15
        var lp1 = 0.0
        var lp2 = 0.0
        var lp3 = 0.0
        var lp4 = 0.0
        let edgeFrames = min(Int(sampleRate * 0.16), Int(frameCount) / 4)

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let white = (Double(Int64(bitPattern: seed)) / Double(Int64.max))
            // 4-pole deep warm low-pass (<450Hz) produces soft airy wind, never static hiss
            lp1 = lp1 * 0.965 + white * 0.035
            lp2 = lp2 * 0.965 + lp1 * 0.035
            lp3 = lp3 * 0.965 + lp2 * 0.035
            lp4 = lp4 * 0.965 + lp3 * 0.035

            let wave = 0.55 + 0.45 * sin(2.0 * Double.pi * 0.20 * t)
            var edge = 1.0
            if frame < edgeFrames {
                edge = Double(frame) / Double(edgeFrames)
            } else if frame > Int(frameCount) - edgeFrames {
                edge = Double(Int(frameCount) - frame) / Double(edgeFrames)
            }
            samples[frame] = Float(tanh(lp4 * 9.0 * wave * edge)) * 0.52
        }
        return buffer
    }

    private struct SynthNote {
        let freqStart: Double
        let freqEnd: Double
        let start: Double
        let duration: Double
        let gain: Double
        let warmth: Double
    }

    private func makeLayeredNotesBuffer(
        format: AVAudioFormat,
        notes: [SynthNote]
    ) -> AVAudioPCMBuffer? {
        let totalDuration = notes.map { $0.start + $0.duration }.max() ?? 0.1
        let frameCount = AVAudioFrameCount(max(1, Int(totalDuration * sampleRate)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        for i in 0..<Int(frameCount) {
            samples[i] = 0
        }

        for note in notes {
            let startFrame = max(0, Int(note.start * sampleRate))
            let durFrames = max(1, Int(note.duration * sampleRate))
            let endFrame = min(Int(frameCount), startFrame + durFrames)

            var phase = 0.0
            for frame in startFrame..<endFrame {
                let localT = Double(frame - startFrame) / sampleRate
                let progress = Double(frame - startFrame) / Double(durFrames)
                let freq = note.freqStart + (note.freqEnd - note.freqStart) * progress
                phase += (2.0 * Double.pi * freq) / sampleRate

                let attack = min(1.0, localT / 0.007)
                let decay = exp(-progress * 4.2)
                let tailFade = progress > 0.85 ? max(0.0, (1.0 - progress) / 0.15) : 1.0
                let env = attack * decay * tailFade

                let fundamental = sin(phase)
                let second = note.warmth * sin(2.0 * phase)
                let third = (note.warmth * 0.35) * sin(3.0 * phase)
                samples[frame] += Float((fundamental + second + third) * env * note.gain)
            }
        }

        // Soft limiter to guarantee clip-free output (|sample| <= 0.96)
        for i in 0..<Int(frameCount) {
            samples[i] = Float(tanh(Double(samples[i]))) * 0.95
        }
        return buffer
    }

    /// Synthesizes a lush 16-second seamless pastoral loop (warm acoustic guitar arpeggio,
    /// gentle kalimba melody, and soft bass root across C - Am - F - G - Em - Am - F - G).
    private func makePastoralLoopBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let duration: Double = 16.0
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        for i in 0..<Int(frameCount) {
            samples[i] = 0
        }

        // 8 two-second bars: (bass, arpeggio 4 notes, gentle kalimba accent)
        let bars: [(bass: Double, arp: [Double], melody: (Double, Double)?)] = [
            // Bar 1: C major
            (130.81, [261.63, 329.63, 392.00, 523.25], (659.25, 0.5)),
            // Bar 2: A minor
            (110.00, [220.00, 261.63, 329.63, 440.00], (523.25, 1.0)),
            // Bar 3: F major
            (174.61, [261.63, 349.23, 440.00, 523.25], (659.25, 0.5)),
            // Bar 4: G major
            (196.00, [293.66, 392.00, 493.88, 587.33], (587.33, 1.0)),
            // Bar 5: E minor
            (164.81, [246.94, 329.63, 392.00, 493.88], (783.99, 0.5)),
            // Bar 6: A minor
            (110.00, [220.00, 329.63, 440.00, 523.25], (659.25, 1.0)),
            // Bar 7: F major
            (174.61, [261.63, 349.23, 440.00, 523.25], (587.33, 0.5)),
            // Bar 8: G -> C gentle resolve
            (196.00, [293.66, 392.00, 493.88, 392.00], (523.25, 1.25))
        ]

        func addPluck(freq: Double, start: Double, dur: Double, gain: Double, harmonicMix: Double) {
            let startFrame = max(0, Int(start * sampleRate))
            let durFrames = max(1, Int(dur * sampleRate))
            let endFrame = min(Int(frameCount), startFrame + durFrames)
            for frame in startFrame..<endFrame {
                let localT = Double(frame - startFrame) / sampleRate
                let progress = Double(frame - startFrame) / Double(durFrames)
                let attack = min(1.0, localT / 0.030)
                let decay = exp(-progress * 3.1)
                let env = attack * decay
                let tone = sin(2.0 * Double.pi * freq * localT) * 0.78
                    + sin(4.0 * Double.pi * freq * localT) * harmonicMix
                samples[frame] += Float(tone * env * gain)
            }
        }

        for (barIdx, bar) in bars.enumerated() {
            let barStart = Double(barIdx) * 2.0
            // Soft warm bass cushion
            addPluck(freq: bar.bass, start: barStart, dur: 1.9, gain: 0.16, harmonicMix: 0.08)
            // Acoustic guitar arpeggio
            for (step, freq) in bar.arp.enumerated() {
                addPluck(freq: freq, start: barStart + Double(step) * 0.5, dur: 1.35, gain: 0.17, harmonicMix: 0.14)
            }
            // Delicate kalimba chime note
            if let (melFreq, offset) = bar.melody {
                addPluck(freq: melFreq, start: barStart + offset, dur: 1.15, gain: 0.13, harmonicMix: 0.22)
            }
        }

        // Smooth 60ms seamless loop edge fade + soft limiter
        let edgeFrames = min(Int(sampleRate * 0.06), Int(frameCount) / 4)
        for i in 0..<Int(frameCount) {
            var edgeGain = 1.0
            if i < edgeFrames {
                edgeGain = Double(i) / Double(edgeFrames)
            } else if i > Int(frameCount) - edgeFrames {
                edgeGain = Double(Int(frameCount) - i) / Double(edgeFrames)
            }
            samples[i] = Float(tanh(Double(samples[i]) * edgeGain)) * 0.92
        }

        return buffer
    }
}
