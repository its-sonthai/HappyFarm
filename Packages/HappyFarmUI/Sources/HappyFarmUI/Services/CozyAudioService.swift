import AVFoundation
import Foundation

public enum CozySoundEffect: Sendable, CaseIterable {
    case tap
    case plant
    case water
    case harvest
    case coin
    case craft
    case levelUp
    case error
}

/// Lightweight, zero-dependency procedural cozy audio engine built on AVAudioEngine.
/// Synthesizes soft warm marimba/chime tones and a gentle pastoral ambient loop,
/// respecting .ambient audio session mixing and gracefully degrading on headless CI.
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
            bgmPlayer.volume = clamped * 0.14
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
            sfxPlayer.volume = clamped * 0.35
        }
    }

    private let engine = AVAudioEngine()
    private let sfxPlayer = AVAudioPlayerNode()
    private let bgmPlayer = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100
    private var audioFormat: AVAudioFormat?
    private var sfxBuffers: [CozySoundEffect: AVAudioPCMBuffer] = [:]
    private var bgmBuffer: AVAudioPCMBuffer?
    private var isEngineConfigured = false
    private var isEngineUnavailable = false
    private var isPausedForBackground = false

    public init() {}

    public func play(_ effect: CozySoundEffect) {
        guard sfxVolume > 0.001, !isPausedForBackground else { return }
        guard ensureEngineStarted() else { return }
        guard let buffer = sfxBuffers[effect] else { return }

        sfxPlayer.volume = sfxVolume * 0.35
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !sfxPlayer.isPlaying {
            sfxPlayer.play()
        }
    }

    public func startBGMIfReady() {
        guard bgmVolume > 0.001, !isPausedForBackground else { return }
        guard ensureEngineStarted(), let bgmBuffer else { return }

        bgmPlayer.volume = bgmVolume * 0.14
        if !bgmPlayer.isPlaying {
            bgmPlayer.stop()
            bgmPlayer.scheduleBuffer(bgmBuffer, at: nil, options: .loops, completionHandler: nil)
            bgmPlayer.play()
        }
    }

    public func pauseForBackground() {
        isPausedForBackground = true
        if bgmPlayer.isPlaying { bgmPlayer.pause() }
        if sfxPlayer.isPlaying { sfxPlayer.pause() }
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
        } catch {
            // Gracefully ignore when audio hardware is unavailable
        }
    }

    // MARK: - Procedural Tone & Loop Synthesis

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
        engine.connect(sfxPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(bgmPlayer, to: engine.mainMixerNode, format: format)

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
        sfxBuffers[.tap] = makeChimeBuffer(format: format, notes: [(523.25, 0.0, 0.055)])
        sfxBuffers[.plant] = makeChimeBuffer(format: format, notes: [(392.0, 0.0, 0.06), (523.25, 0.04, 0.08)])
        sfxBuffers[.water] = makeChimeBuffer(format: format, notes: [(587.33, 0.0, 0.07), (783.99, 0.05, 0.09), (987.77, 0.10, 0.10)])
        sfxBuffers[.harvest] = makeChimeBuffer(format: format, notes: [(523.25, 0.0, 0.09), (659.25, 0.05, 0.09), (783.99, 0.10, 0.14)])
        sfxBuffers[.coin] = makeChimeBuffer(format: format, notes: [(1046.5, 0.0, 0.07), (1318.5, 0.055, 0.14)])
        sfxBuffers[.craft] = makeChimeBuffer(format: format, notes: [(440.0, 0.0, 0.08), (659.25, 0.06, 0.12)])
        sfxBuffers[.levelUp] = makeChimeBuffer(format: format, notes: [
            (523.25, 0.0, 0.10),
            (659.25, 0.08, 0.10),
            (783.99, 0.16, 0.12),
            (1046.5, 0.24, 0.24)
        ])
        sfxBuffers[.error] = makeChimeBuffer(format: format, notes: [(246.94, 0.0, 0.08), (196.0, 0.06, 0.12)])

        bgmBuffer = makePastoralLoopBuffer(format: format)
    }

    private func makeChimeBuffer(
        format: AVAudioFormat,
        notes: [(freq: Double, start: Double, duration: Double)]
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

            for frame in startFrame..<endFrame {
                let localT = Double(frame - startFrame) / sampleRate
                let progress = Double(frame - startFrame) / Double(durFrames)
                let attack = min(1.0, localT / 0.008)
                let decay = exp(-progress * 4.5)
                let env = attack * decay

                let fundamental = sin(2.0 * Double.pi * note.freq * localT)
                let harmonic = 0.22 * sin(4.0 * Double.pi * note.freq * localT)
                samples[frame] += Float((fundamental + harmonic) * env * 0.45)
            }
        }
        return buffer
    }

    /// Synthesizes an 8-second gentle pastoral acoustic arpeggio loop (C - F - G - C).
    private func makePastoralLoopBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let duration: Double = 8.0
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let samples = buffer.floatChannelData?[0] else { return nil }

        for i in 0..<Int(frameCount) {
            samples[i] = 0
        }

        // Gentle pentatonic/pastoral plucked notes across 4 two-second bars
        let sequence: [(freq: Double, start: Double, dur: Double)] = [
            // Bar 1: C major
            (261.63, 0.0, 1.8), (329.63, 0.5, 1.4), (392.00, 1.0, 1.2), (523.25, 1.5, 1.1),
            // Bar 2: F major
            (349.23, 2.0, 1.8), (440.00, 2.5, 1.4), (523.25, 3.0, 1.2), (440.00, 3.5, 1.1),
            // Bar 3: G major
            (392.00, 4.0, 1.8), (493.88, 4.5, 1.4), (587.33, 5.0, 1.2), (493.88, 5.5, 1.1),
            // Bar 4: C major gentle resolve
            (261.63, 6.0, 1.9), (392.00, 6.5, 1.4), (329.63, 7.0, 1.0), (523.25, 7.5, 0.5)
        ]

        for note in sequence {
            let startFrame = max(0, Int(note.start * sampleRate))
            let durFrames = max(1, Int(note.dur * sampleRate))
            let endFrame = min(Int(frameCount), startFrame + durFrames)

            for frame in startFrame..<endFrame {
                let localT = Double(frame - startFrame) / sampleRate
                let progress = Double(frame - startFrame) / Double(durFrames)
                let attack = min(1.0, localT / 0.035)
                let decay = exp(-progress * 3.0)
                let env = attack * decay

                let tone = sin(2.0 * Double.pi * note.freq * localT) * 0.7
                    + sin(4.0 * Double.pi * note.freq * localT) * 0.12
                samples[frame] += Float(tone * env * 0.25)
            }
        }
        return buffer
    }
}
