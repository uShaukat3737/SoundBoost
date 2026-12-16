import Testing
@testable import SoundBoostCore

@Test func presetsAreValidAndLookupRejectsUnknownNames() {
    #expect(EQPreset.named("nope") == nil)
    #expect(EQPreset.named("Flat")?.gains == [Float](repeating: 0, count: AudioSettings.bandCount))
    #expect(Set(EQPreset.all.map(\.name)).count == EQPreset.all.count)
    #expect(EQPreset.all.count >= 8)
    for preset in EQPreset.all {
        #expect(preset.gains.count == AudioSettings.bandCount, "\(preset.name)")
        #expect(preset.gains.allSatisfy { AudioSettings.eqGainRange.contains($0) }, "\(preset.name)")
    }
}
