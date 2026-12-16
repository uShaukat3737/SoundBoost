import Foundation
import Testing
@testable import SoundBoostCore

@Test func chainRejectsInvalidFormat() {
    #expect(throws: EffectChainError.self) { try EffectChain(sampleRate: 0, maxFrames: 512) }
    #expect(throws: EffectChainError.self) { try EffectChain(sampleRate: 48_000, maxFrames: 0) }
    #expect(throws: EffectChainError.self) { try EffectChain(sampleRate: .nan, maxFrames: 512) }
}

let rate = 48_000.0

func sine(_ hz: Double, amplitude: Float, frames: Int) -> [Float] {
    (0..<frames).map { amplitude * Float(sin(2 * .pi * hz * Double($0) / rate)) }
}

func peak(_ x: ArraySlice<Float>) -> Float { x.map(abs).max() ?? 0 }
func rms(_ x: ArraySlice<Float>) -> Float { (x.map { $0 * $0 }.reduce(0, +) / Float(max(1, x.count))).squareRoot() }

/// Runs a signal through a chain, as one block (the chain splits it into `maxFrames` chunks).
func run(_ chain: EffectChain, _ signal: [Float]) -> [Float] {
    process(signal, signal) { chain.process(left: $0, right: $1, frames: $2) }.0
}

@Test func limiterStopsMaxBoostFromClipping() throws {
    let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
    var s = AudioSettings()
    s.boostDB = AudioSettings.boostRange.upperBound
    chain.apply(s)
    let out = run(chain, sine(440, amplitude: 0.9, frames: 48_000))
    let settled = out[24_000...]
    #expect(out.allSatisfy { $0.isFinite })
    #expect(peak(settled) <= 1.0)
    #expect(peak(settled) > 0.8)
}

@Test func everyEffectOnStaysFiniteAndBoundedOnNoise() throws {
    let chain = try EffectChain(sampleRate: rate, maxFrames: 256)
    var s = AudioSettings()
    s.presetName = "Loudness"
    s.eqGains = EQPreset.named("Loudness")!.gains
    for keyPath in [\AudioSettings.nightMode, \.ambience, \.spatial, \.reverb, \.delay, \.width] {
        s[keyPath: keyPath] = EffectSetting(enabled: true, amount: 1)
    }
    s.pitchEnabled = true
    s.pitchSemitones = 5
    s.balance = 0.3
    s.boostDB = 15
    chain.apply(s)
    var generator = SystemRandomNumberGenerator()
    let noise = (0..<48_000).map { _ in Float.random(in: -1...1, using: &generator) }
    let out = run(chain, noise)
    #expect(out.allSatisfy { $0.isFinite && abs($0) <= Limiter.ceiling })
    #expect(rms(out[24_000...]) > 0.05)
}

@Test func bassBoostRaisesLowFrequencies() throws {
    func level(_ preset: String) throws -> Float {
        let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
        var s = AudioSettings()
        s.boostDB = 0
        s.eqGains = EQPreset.named(preset)!.gains
        chain.apply(s)
        return rms(run(chain, sine(50, amplitude: 0.1, frames: 48_000))[24_000...])
    }
    let boosted = try level("Bass Boost"), flat = try level("Flat")
    #expect(boosted > flat * 1.8)
}

@Test func nightModeNarrowsLoudQuietGap() throws {
    func ratio(night: Bool) throws -> Float {
        let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
        var s = AudioSettings()
        s.boostDB = 0
        s.nightMode = EffectSetting(enabled: night, amount: 1)
        chain.apply(s)
        let signal = sine(440, amplitude: 0.02, frames: 48_000) + sine(440, amplitude: 0.8, frames: 48_000)
        let out = run(chain, signal)
        return rms(out[72_000...]) / rms(out[24_000..<48_000])
    }
    let withNight = try ratio(night: true), without = try ratio(night: false)
    #expect(withNight < without * 0.5)
}

@Test func disabledChainPassesAudioThroughUntouched() throws {
    let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
    var s = AudioSettings()
    s.enabled = false
    s.boostDB = 15
    chain.apply(s)
    let input = sine(440, amplitude: 0.5, frames: 2_000)
    #expect(run(chain, input) == input)
}

func settledRMS(_ s: AudioSettings, _ signal: [Float]) throws -> Float {
    let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
    chain.apply(s)
    return rms(run(chain, signal)[24_000...])
}

func quiet() -> AudioSettings { var s = AudioSettings(); s.boostDB = 0; return s }

@Test func headphoneProfileAppliesFiltersAndPreamp() throws {
    let tone = sine(1_000, amplitude: 0.05, frames: 48_000)
    var s = quiet()
    let flat = try settledRMS(s, tone)
    s.headphoneProfile = HeadphoneProfile(name: "Test", preamp: 0, filters: [ParametricFilter(kind: .peak, frequency: 1_000, gain: 10, q: 1)])
    let boosted = try settledRMS(s, tone)
    #expect(abs(boosted / flat - 3.162) < 0.2)
    s.headphoneProfile = HeadphoneProfile(name: "Test", preamp: -6, filters: [ParametricFilter(kind: .peak, frequency: 15_000, gain: 1, q: 1)])
    #expect(abs(try settledRMS(s, tone) / flat - 0.501) < 0.05)
    s.headphoneEQEnabled = false
    #expect(abs(try settledRMS(s, tone) / flat - 1) < 0.02)
}

@Test func clarityLiftsHighs() throws {
    let tone = sine(8_000, amplitude: 0.05, frames: 48_000)
    var s = quiet()
    let off = try settledRMS(s, tone)
    s.clarity = EffectSetting(enabled: true, amount: 1)
    #expect(try settledRMS(s, tone) > off * 1.5)
}

@Test func multibandCompressorNarrowsLoudQuietGap() throws {
    func ratio(_ on: Bool) throws -> Float {
        var s = quiet()
        s.multiband = EffectSetting(enabled: on, amount: 1)
        let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
        chain.apply(s)
        let out = run(chain, sine(440, amplitude: 0.02, frames: 48_000) + sine(440, amplitude: 0.8, frames: 48_000))
        #expect(out.allSatisfy { $0.isFinite })
        return rms(out[72_000...]) / rms(out[24_000..<48_000])
    }
    let on = try ratio(true), off = try ratio(false)
    #expect(on < off * 0.7)
}

@Test func phaseInvertInChainFlipsRight() throws {
    let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
    var s = quiet()
    s.eqEnabled = false
    s.phaseInvert = true
    chain.apply(s)
    let input = sine(440, amplitude: 0.5, frames: 1_000)
    let (l, r) = process(input, input) { chain.process(left: $0, right: $1, frames: $2) }
    #expect(l == input && r == input.map { -$0 })
}

@Test func preampScalesBeforeTheEQAndIsClamped() throws {
    var s = quiet()
    s.preampDB = 99
    #expect(s.clamped().preampDB == AudioSettings.preampRange.upperBound)
    s.preampDB = .nan
    #expect(s.clamped().preampDB == 0)

    let tone = sine(1_000, amplitude: 0.1, frames: 48_000)
    s.preampDB = 0
    let flat = try settledRMS(s, tone)
    s.preampDB = -6
    #expect(abs(try settledRMS(s, tone) / flat - 0.501) < 0.01)
}
