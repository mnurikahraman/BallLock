import AVFoundation
import BallLockCore
import os

@MainActor
protocol SoundPlaying: AnyObject {
    /// Renders and loads every sound; safe to call more than once.
    func prepare()
    func play(_ effect: SoundEffect)
}

/// Plays the game's synthesized sounds. Every `SoundEffect` is rendered once by `Synth`
/// into a PCM buffer, then played on a small round-robin pool of player nodes.
/// The `.ambient` session respects the silent switch and mixes with the player's music.
@MainActor
final class SoundEngine: SoundPlaying {
    private static let sampleRate = 44_100.0
    private static let voices = 8

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [SoundEffect: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var isPrepared = false
    private let logger = Logger(subsystem: "com.balllock.app", category: "sound")

    func prepare() {
        guard !isPrepared else { return }
        isPrepared = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            logger.error("Audio session setup failed: \(error.localizedDescription, privacy: .public)")
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1) else {
            logger.error("Audio format unavailable")
            return
        }
        for _ in 0..<Self.voices {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        for effect in SoundEffect.allCases {
            let samples = Synth.render(effect.recipe, sampleRate: Self.sampleRate)
            guard
                let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
                let channel = buffer.floatChannelData?[0]
            else { continue }
            for (i, sample) in samples.enumerated() { channel[i] = sample }
            buffer.frameLength = AVAudioFrameCount(samples.count)
            buffers[effect] = buffer
        }
        engine.prepare()
        startEngineIfNeeded()
    }

    func play(_ effect: SoundEffect) {
        prepare()
        guard !players.isEmpty, let buffer = buffers[effect.normalized], startEngineIfNeeded() else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    /// The engine stops on interruptions and route changes; restart it lazily.
    @discardableResult
    private func startEngineIfNeeded() -> Bool {
        if engine.isRunning { return true }
        do {
            try engine.start()
            return true
        } catch {
            logger.error("Audio engine failed to start: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}

/// Silent stand-in for tests and previews.
@MainActor
final class MutedSound: SoundPlaying {
    private(set) var played: [SoundEffect] = []
    func prepare() {}
    func play(_ effect: SoundEffect) { played.append(effect) }
}
