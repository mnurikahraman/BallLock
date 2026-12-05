import Testing
@testable import BallLockCore

@Suite("Synth")
struct SynthTests {
    let rate = 44_100.0

    @Test func everySoundRendersAudibleAndUnclipped() {
        #expect(SoundEffect.allCases.count == 21)
        for effect in SoundEffect.allCases {
            let samples = Synth.render(effect.recipe, sampleRate: rate)
            let peak = samples.map { abs($0) }.max() ?? 0
            #expect(peak > 0.01, "\(effect) is silent")
            #expect(peak <= 1)
            #expect(samples.count == Int((effect.recipe.length * rate).rounded(.up)) + 1)
        }
    }

    @Test func hitPitchRisesASemitonePerComboAndCaps() {
        #expect(isClose(SoundEffect.hit(combo: 0).recipe.tones[0].frequency, 420))
        #expect(isClose(SoundEffect.hit(combo: 12).recipe.tones[0].frequency, 840, 1e-6))
        #expect(SoundEffect.hit(combo: 40).normalized == .hit(combo: 14))
        #expect(SoundEffect.hit(combo: 40).recipe == SoundEffect.hit(combo: 14).recipe)
        #expect(SoundEffect.miss.normalized == .miss)
    }

    @Test func delayedVoicesStartSilent() {
        let samples = Synth.render(SoundEffect.perfect.recipe, sampleRate: rate)
        let firstVoice = Int(0.03 * rate)
        #expect(samples[..<firstVoice].allSatisfy { $0 == 0 })
        #expect(samples[firstVoice..<(firstVoice + 2000)].contains { abs($0) > 0.01 })
    }

    @Test func levelClearedIsFiveNotes() {
        let recipe = SoundEffect.levelCleared.recipe
        #expect(recipe.tones.map(\.frequency) == [523, 659, 784, 1047, 1319])
        #expect(isClose(recipe.length, 0.32 + 0.26))
    }

    @Test func noiseIsDeterministicPerSeed() {
        let recipe = SoundEffect.miss.recipe
        #expect(Synth.render(recipe, sampleRate: rate, seed: 3) == Synth.render(recipe, sampleRate: rate, seed: 3))
        #expect(Synth.render(recipe, sampleRate: rate, seed: 3) != Synth.render(recipe, sampleRate: rate, seed: 4))
    }

    @Test func envelopeRisesThenDecays() {
        #expect(isClose(Synth.envelope(0, duration: 0.2, peak: 0.3), Synth.silence))
        #expect(isClose(Synth.envelope(0.01, duration: 0.2, peak: 0.3), 0.3, 1e-9))
        #expect(Synth.envelope(0.1, duration: 0.2, peak: 0.3) < 0.3)
        #expect(isClose(Synth.envelope(0.2, duration: 0.2, peak: 0.3), Synth.silence, 1e-9))
    }

    @Test func waveformsStayInRange() {
        for waveform in [Waveform.sine, .triangle, .square, .sawtooth] {
            for k in 0..<100 {
                let v = Synth.wave(waveform, Double(k) / 100)
                #expect(v >= -1 && v <= 1)
            }
        }
        #expect(isClose(Synth.wave(.triangle, 0.25), 1))
        #expect(isClose(Synth.wave(.triangle, 0.75), -1))
    }
}
