import Foundation
import Testing
@testable import SoundBoostCore

@Test func profilesCaptureAndRestoreSoundOnly() throws {
    var s = AudioSettings()
    s.boostDB = 11
    s.eqMode = .thirtyOne
    s.eqGains31[3] = 5
    s.surround.enabled = true
    s.nightMode.enabled = true
    s.outputDeviceUID = "speakers"
    s.customPresets = [CustomPreset(name: "Mine", gains: [])]

    let profiles = try ProfileLibrary.saving(name: " Movie night ", from: s, to: [])
    #expect(profiles.map(\.name) == ["Movie night"])
    #expect(profiles[0].sound.customPresets.isEmpty && profiles[0].sound.outputDeviceUID == nil)

    var other = AudioSettings()
    other.outputDeviceUID = "headphones"
    other.profiles = profiles
    other.applyProfile(profiles[0])
    #expect(other.boostDB == 11 && other.eqMode == .thirtyOne && other.eqGains31[3] == 5)
    #expect(other.surround.enabled && other.nightMode.enabled)
    #expect(other.outputDeviceUID == "headphones" && other.profiles == profiles && other.customPresets.isEmpty)
}

@Test func profileNamesAreValidatedAndReplaceCaseInsensitively() throws {
    #expect(throws: ProfileLibrary.Error.emptyName) { try ProfileLibrary.saving(name: " ", from: AudioSettings(), to: []) }
    let full = (0..<ProfileLibrary.maxCount).map { AudioProfile(name: "p\($0)", sound: AudioSettings()) }
    #expect(throws: ProfileLibrary.Error.full) { try ProfileLibrary.saving(name: "new", from: AudioSettings(), to: full) }
    var s = AudioSettings()
    var profiles = try ProfileLibrary.saving(name: "Music", from: s, to: [])
    s.boostDB = 2
    profiles = try ProfileLibrary.saving(name: "MUSIC", from: s, to: profiles)
    #expect(profiles.count == 1 && profiles[0].name == "MUSIC" && profiles[0].sound.boostDB == 2)
    #expect(ProfileLibrary.removing("music", from: profiles).isEmpty)

    let old = try JSONDecoder().decode(AudioSettings.self, from: Data(#"{"boostDB": 3}"#.utf8))
    #expect(old.profiles.isEmpty)
}
