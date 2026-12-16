import Foundation
import Testing
@testable import SoundBoostCore

@Test func clampedPullsInvalidValuesIntoRange() {
    var s = AudioSettings()
    s.boostDB = 99
    s.eqGains = [50, -50, .nan, 3]
    s.balance = -7
    s.pitchSemitones = .infinity
    s.reverb.amount = 2
    s.delay.amount = .nan

    let c = s.clamped()

    #expect(c.boostDB == AudioSettings.boostRange.upperBound)
    #expect(c.eqGains.count == AudioSettings.bandCount)
    #expect(c.eqGains[0] == AudioSettings.eqGainRange.upperBound)
    #expect(c.eqGains[1] == AudioSettings.eqGainRange.lowerBound)
    #expect(c.eqGains[2] == 0)
    #expect(c.eqGains[3] == 3)
    #expect(c.eqGains[4...].allSatisfy { $0 == 0 })
    #expect(c.balance == -1)
    #expect(c.pitchSemitones == 0)
    #expect(c.reverb.amount == 1)
    #expect(c.delay.amount == 0)
}

@Test func decodingOlderSavedSettingsKeepsValuesAndDefaultsTheRest() throws {
    let old = #"{"boostDB": 9, "presetName": "Rock", "nightMode": {"enabled": true, "amount": 0.7}, "unknownFutureKey": 1}"#
    let s = try JSONDecoder().decode(AudioSettings.self, from: Data(old.utf8))
    #expect(s.boostDB == 9)
    #expect(s.presetName == "Rock")
    #expect(s.nightMode == EffectSetting(enabled: true, amount: 0.7))
    #expect(s.eqGains == AudioSettings().eqGains)
    #expect(s.clarity == AudioSettings().clarity)
    #expect(s.customPresets.isEmpty)
    #expect(s.headphoneProfile == nil)
}

@Test func clampedSanitizesPresetsProfilesAndNewEffects() {
    var s = AudioSettings()
    s.clarity.amount = 5
    s.multiband.amount = -1
    s.customPresets = [
        CustomPreset(name: "  Mine  ", gains: [99, .nan]),
        CustomPreset(name: "mine", gains: [1]),
        CustomPreset(name: "   ", gains: []),
        CustomPreset(name: String(repeating: "x", count: 200), gains: []),
    ]
    let filters = (0..<30).map { _ in ParametricFilter(kind: .peak, frequency: 100_000, gain: .nan, q: 0) }
    s.headphoneProfile = HeadphoneProfile(name: "", preamp: -99, filters: filters)

    let c = s.clamped()
    #expect(c.clarity.amount == 1 && c.multiband.amount == 0)
    #expect(c.customPresets.map(\.name) == ["Mine", String(repeating: "x", count: CustomPreset.maxNameLength)])
    #expect(c.customPresets[0].gains.count == AudioSettings.bandCount)
    #expect(c.customPresets[0].gains[0] == AudioSettings.eqGainRange.upperBound)
    #expect(c.customPresets[0].gains[1] == 0)
    let p = c.headphoneProfile!
    #expect(p.filters.count == HeadphoneProfile.maxFilters)
    #expect(p.name == HeadphoneProfile.untitled)
    #expect(p.preamp == HeadphoneProfile.preampRange.lowerBound)
    #expect(p.filters.allSatisfy { $0.frequency == 20_000 && $0.gain == 0 && $0.q == ParametricFilter.qRange.lowerBound })
}

@Test func boostPercentMatchesVLCScaleAndClampsOutOfRange() {
    #expect(AudioSettings.boostDB(percent: 100) == 0)
    #expect(abs(AudioSettings.boostDB(percent: 200) - 18.06) < 0.01)            // VLC 200%: 2³ = 8× level
    #expect(AudioSettings.boostDB(percent: 200) == AudioSettings.boostRange.upperBound)
    #expect(AudioSettings.boostDB(percent: 50) == 0)                             // below 100%: no boost
    #expect(AudioSettings.boostDB(percent: 500) == AudioSettings.boostRange.upperBound)
    #expect(AudioSettings.boostDB(percent: .nan) == 0)
}

@Test func boostPercentRoundTripsAndClampsOutOfRange() {
    #expect(AudioSettings.boostPercent(db: 0) == 100)
    #expect(AudioSettings.boostPercent(db: AudioSettings.boostRange.upperBound) == 200)
    #expect(abs(AudioSettings.boostPercent(db: AudioSettings.boostDB(percent: 150)) - 150) < 0.01)
    #expect(AudioSettings.boostPercent(db: -10) == 100)
    #expect(AudioSettings.boostPercent(db: 99) == 200)
    #expect(AudioSettings.boostPercent(db: .nan) == 100)
}
