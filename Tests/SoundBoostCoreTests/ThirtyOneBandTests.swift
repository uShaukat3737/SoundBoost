import Testing
@testable import SoundBoostCore

@Test func curveResamplingInterpolatesOnLogFrequencyAndHoldsEnds() {
    let f10 = AudioSettings.bandFrequencies, f31 = AudioSettings.bandFrequencies31
    let ramp: [Float] = (0..<10).map(Float.init)
    #expect(EQCurve.resample(ramp, from: f10, to: f10) == ramp)
    let up = EQCurve.resample(ramp, from: f10, to: f31)
    #expect(up.count == 31)
    #expect(up[0] == 0 && up[30] == 9)
    let at1k = up[f31.firstIndex(of: 1_000)!]
    #expect(abs(at1k - 5) < 0.01)
    #expect(zip(up, up.dropFirst()).allSatisfy { $0 <= $1 })
    #expect(EQCurve.resample([], from: f10, to: f31) == [Float](repeating: 0, count: 31))
}

@Test func thirtyOneBandModeBoostsOneThirdOctaveOnly() throws {
    var s = quiet()
    s.eqMode = .thirtyOne
    let index1k = AudioSettings.bandFrequencies31.firstIndex(of: 1_000)!
    let low = sine(125, amplitude: 0.05, frames: 48_000), mid = sine(1_000, amplitude: 0.05, frames: 48_000)
    let flatLow = try settledRMS(s, low), flatMid = try settledRMS(s, mid)
    s.eqGains31[index1k] = 12
    #expect(try settledRMS(s, mid) > flatMid * 3)
    #expect(abs(try settledRMS(s, low) / flatLow - 1) < 0.05)
    s.eqMode = .ten
    #expect(abs(try settledRMS(s, mid) / flatMid - 1) < 0.05)
}

@Test func presetsFillBothCurvesAndOldSettingsDefaultToTenBands() {
    var s = AudioSettings()
    #expect(s.eqMode == .ten && s.eqGains31 == [Float](repeating: 0, count: 31))
    s.eqMode = .thirtyOne
    s.selectPreset(named: "Bass Boost")
    #expect(s.eqGains31[0] == 7 && s.eqGains31[30] == 0)
    s.eqGains31 = [99]
    #expect(s.clamped().eqGains31.count == 31 && s.clamped().eqGains31[0] == AudioSettings.eqGainRange.upperBound)
}
