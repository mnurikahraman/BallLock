import Foundation

public enum Waveform: Sendable, Equatable {
    case sine, triangle, square, sawtooth
}

/// One oscillator note, modelled on the prototype's WebAudio `Sfx.tone`.
public struct Tone: Sendable, Equatable {
    public var frequency: Double
    public var duration: Double
    public var waveform: Waveform
    public var volume: Double
    /// Exponential pitch glide to `frequency * slide` (floored at 40 Hz) over the duration.
    public var slide: Double?
    public var delay: Double

    public init(_ frequency: Double, _ duration: Double, _ waveform: Waveform, volume: Double, slide: Double? = nil, delay: Double = 0) {
        self.frequency = frequency
        self.duration = duration
        self.waveform = waveform
        self.volume = volume
        self.slide = slide
        self.delay = delay
    }
}

/// Band-passed white noise burst, modelled on the prototype's `Sfx.noise`.
public struct NoiseBurst: Sendable, Equatable {
    public var duration: Double
    public var volume: Double
    public var centerFrequency: Double
    public var delay: Double

    public init(_ duration: Double, volume: Double, centerFrequency: Double, delay: Double = 0) {
        self.duration = duration
        self.volume = volume
        self.centerFrequency = centerFrequency
        self.delay = delay
    }
}

public struct SoundRecipe: Sendable, Equatable {
    public var tones: [Tone]
    public var noises: [NoiseBurst]

    public init(tones: [Tone] = [], noises: [NoiseBurst] = []) {
        self.tones = tones
        self.noises = noises
    }

    /// Seconds until the last voice ends.
    public var length: Double {
        let ends = tones.map { $0.delay + $0.duration } + noises.map { $0.delay + $0.duration }
        return ends.max() ?? 0
    }
}

/// Every sound in the game. The app pre-renders `allCases` once and plays buffers.
public enum SoundEffect: Hashable, Sendable {
    case hit(combo: Int)
    case perfect
    case miss
    case levelCleared
    case gameOver
    case click
    case start
    /// Shackle slamming shut at a level start.
    case lockClose
    /// Shackle springing open when a level is cleared.
    case unlock
    case gold
    case ice
    case crack
    case bomb

    /// Hit pitch rises one semitone per combo step up to this many.
    public static let maxComboPitch = 14

    public static var allCases: [SoundEffect] {
        (0...maxComboPitch).map { SoundEffect.hit(combo: $0) } + [.perfect, .miss, .levelCleared, .gameOver, .click, .start, .lockClose, .unlock, .gold, .ice, .crack, .bomb]
    }

    /// Same sound, with the combo clamped to a pre-rendered variant.
    public var normalized: SoundEffect {
        if case let .hit(combo) = self { return .hit(combo: min(max(combo, 0), Self.maxComboPitch)) }
        return self
    }

    public var recipe: SoundRecipe {
        switch normalized {
        case let .hit(combo):
            let f = 420 * pow(2, Double(combo) / 12)
            return SoundRecipe(
                tones: [Tone(f, 0.14, .triangle, volume: 0.28, slide: 1.9)],
                noises: [NoiseBurst(0.18, volume: 0.22, centerFrequency: 2400)]
            )
        case .perfect:
            return SoundRecipe(tones: [
                Tone(1320, 0.16, .sine, volume: 0.16, delay: 0.03),
                Tone(1980, 0.26, .sine, volume: 0.12, delay: 0.09),
            ])
        case .miss:
            return SoundRecipe(
                tones: [Tone(150, 0.32, .sawtooth, volume: 0.18, slide: 0.5)],
                noises: [NoiseBurst(0.2, volume: 0.12, centerFrequency: 400)]
            )
        case .levelCleared:
            let notes: [Double] = [523, 659, 784, 1047, 1319]
            return SoundRecipe(tones: notes.enumerated().map { i, f in
                Tone(f, 0.26, .triangle, volume: 0.2, delay: Double(i) * 0.08)
            })
        case .gameOver:
            let notes: [Double] = [392, 311, 233]
            return SoundRecipe(tones: notes.enumerated().map { i, f in
                Tone(f, 0.34, .square, volume: 0.09, slide: 0.9, delay: Double(i) * 0.17)
            })
        case .click:
            return SoundRecipe(tones: [Tone(900, 0.05, .square, volume: 0.05)])
        case .start:
            return SoundRecipe(tones: [
                Tone(660, 0.08, .triangle, volume: 0.15),
                Tone(990, 0.12, .triangle, volume: 0.15, delay: 0.07),
            ])
        case .lockClose:
            // Metallic clack timed with the shackle landing (~0.25 s after the level starts).
            return SoundRecipe(
                tones: [Tone(180, 0.12, .square, volume: 0.1, slide: 0.6, delay: 0.24), Tone(2400, 0.05, .triangle, volume: 0.08, delay: 0.24)],
                noises: [NoiseBurst(0.07, volume: 0.25, centerFrequency: 3200, delay: 0.24)]
            )
        case .unlock:
            return SoundRecipe(
                tones: [Tone(240, 0.1, .square, volume: 0.1, slide: 1.6), Tone(1568, 0.3, .sine, volume: 0.12, delay: 0.12)],
                noises: [NoiseBurst(0.09, volume: 0.25, centerFrequency: 2600)]
            )
        case .gold:
            return SoundRecipe(tones: [
                Tone(1760, 0.12, .sine, volume: 0.12),
                Tone(2637, 0.22, .sine, volume: 0.1, delay: 0.06),
            ])
        case .ice:
            return SoundRecipe(
                tones: [Tone(2093, 0.4, .sine, volume: 0.1, slide: 0.5)],
                noises: [NoiseBurst(0.35, volume: 0.12, centerFrequency: 6000)]
            )
        case .crack:
            return SoundRecipe(
                tones: [Tone(320, 0.08, .square, volume: 0.08, slide: 0.7)],
                noises: [NoiseBurst(0.1, volume: 0.3, centerFrequency: 1800)]
            )
        case .bomb:
            return SoundRecipe(
                tones: [Tone(90, 0.5, .sawtooth, volume: 0.2, slide: 0.4)],
                noises: [NoiseBurst(0.5, volume: 0.35, centerFrequency: 300)]
            )
        }
    }
}

/// Offline renderer: turns a recipe into mono float samples in [-1, 1].
public enum Synth {
    static let silence = 0.0001
    static let attack = 0.01

    public static func render(_ recipe: SoundRecipe, sampleRate: Double, seed: UInt64 = 1) -> [Float] {
        let count = Int((recipe.length * sampleRate).rounded(.up)) + 1
        var out = [Double](repeating: 0, count: count)
        for tone in recipe.tones { add(tone, to: &out, sampleRate: sampleRate) }
        var rng = SeededGenerator(seed: seed)
        for noise in recipe.noises { add(noise, to: &out, sampleRate: sampleRate, rng: &rng) }
        return out.map { Float(min(1, max(-1, $0))) }
    }

    private static func add(_ tone: Tone, to out: inout [Double], sampleRate: Double) {
        let start = Int(tone.delay * sampleRate)
        let length = Int(tone.duration * sampleRate)
        let endFrequency = tone.slide.map { max(40, tone.frequency * $0) } ?? tone.frequency
        var phase = 0.0
        for n in 0..<length {
            let i = start + n
            guard i < out.count else { break }
            let t = Double(n) / sampleRate
            let progress = t / tone.duration
            let frequency = tone.frequency * pow(endFrequency / tone.frequency, progress)
            out[i] += wave(tone.waveform, phase) * envelope(t, duration: tone.duration, peak: tone.volume)
            phase += frequency / sampleRate
            phase -= phase.rounded(.down)
        }
    }

    private static func add(_ noise: NoiseBurst, to out: inout [Double], sampleRate: Double, rng: inout SeededGenerator) {
        // RBJ band-pass (constant 0 dB peak), Q = 0.7 as in the prototype.
        let w0 = 2 * Double.pi * noise.centerFrequency / sampleRate
        let alpha = sin(w0) / (2 * 0.7)
        let a0 = 1 + alpha
        let b0 = alpha / a0, b2 = -alpha / a0
        let a1 = -2 * cos(w0) / a0, a2 = (1 - alpha) / a0
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

        let start = Int(noise.delay * sampleRate)
        let length = Int(noise.duration * sampleRate)
        for n in 0..<length {
            let i = start + n
            guard i < out.count else { break }
            let x = Double.random(in: -1...1, using: &rng)
            let y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x
            y2 = y1; y1 = y
            let t = Double(n) / sampleRate
            let gain = noise.volume * pow(silence / noise.volume, t / noise.duration)
            out[i] += y * gain
        }
    }

    /// Exponential attack to `peak` in 10 ms, then exponential decay to silence at `duration`.
    static func envelope(_ t: Double, duration: Double, peak: Double) -> Double {
        if t < attack {
            return silence * pow(peak / silence, t / attack)
        }
        let decay = max(duration - attack, 1e-6)
        return peak * pow(silence / peak, min(1, (t - attack) / decay))
    }

    static func wave(_ waveform: Waveform, _ phase: Double) -> Double {
        switch waveform {
        case .sine: return sin(2 * Double.pi * phase)
        case .square: return phase < 0.5 ? 1 : -1
        case .sawtooth: return 2 * phase - 1
        case .triangle:
            if phase < 0.25 { return 4 * phase }
            if phase < 0.75 { return 2 - 4 * phase }
            return 4 * phase - 4
        }
    }
}
