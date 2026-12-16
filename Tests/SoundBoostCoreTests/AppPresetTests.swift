import Foundation
import Testing
@testable import SoundBoostCore

@Test func appPresetPicksFrontmostPlayingAppWithARule() {
    let rules = ["com.spotify.client": "Bass Boost", "com.apple.TV": "Vocal", "gone.app": "Deleted"]
    let available: Set<String> = ["Flat", "Bass Boost", "Vocal"]
    func pick(_ playing: [String], _ front: String?) -> String? {
        AppPresetRules.preset(playing: playing, frontmost: front, rules: rules, available: available)
    }
    #expect(pick(["com.spotify.client", "com.apple.TV"], "com.apple.TV") == "Vocal")
    #expect(pick(["com.spotify.client", "com.apple.TV"], "com.apple.Safari") == "Vocal")  // sorted, stable
    #expect(pick(["com.spotify.client"], nil) == "Bass Boost")
    #expect(pick(["com.apple.Safari"], "com.apple.Safari") == nil)
    #expect(pick([], nil) == nil)
    #expect(pick(["gone.app"], "gone.app") == nil)  // preset was deleted
}

@Test func appPresetSettingsDefaultAndClamp() throws {
    let old = try JSONDecoder().decode(AudioSettings.self, from: Data(#"{"boostDB": 3}"#.utf8))
    #expect(!old.autoSwitchEQ && old.appPresets.isEmpty)
    var s = AudioSettings()
    s.appPresets = ["a": "Flat", "": "Rock", "b": ""]
    #expect(s.clamped().appPresets == ["a": "Flat"])
}
