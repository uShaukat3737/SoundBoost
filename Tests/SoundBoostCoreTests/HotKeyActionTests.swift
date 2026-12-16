import Testing
@testable import SoundBoostCore

@Test func hotkeyActionsClampWrapAndToggle() {
    var s = AudioSettings()
    s.boostDB = AudioSettings.boostRange.upperBound - 0.5
    HotKeyAction.boostUp.apply(to: &s)
    #expect(s.boostDB == AudioSettings.boostRange.upperBound)
    s.boostDB = 0.5
    HotKeyAction.boostDown.apply(to: &s)
    #expect(s.boostDB == 0)

    HotKeyAction.togglePower.apply(to: &s)
    #expect(s.enabled == false)
    HotKeyAction.toggleEQ.apply(to: &s)
    #expect(s.eqEnabled == false)

    s.customPresets = [CustomPreset(name: "Mine", gains: [4])]
    s.presetName = EQPreset.all.last!.name
    HotKeyAction.nextPreset.apply(to: &s)
    #expect(s.presetName == "Mine" && s.eqGains[0] == 4)
    HotKeyAction.nextPreset.apply(to: &s)
    #expect(s.presetName == EQPreset.all[0].name)
    s.presetName = "Custom"
    HotKeyAction.nextPreset.apply(to: &s)
    #expect(s.presetName == EQPreset.all[0].name)
    #expect(Set(HotKeyAction.allCases.map(\.defaultShortcut.display)).count == HotKeyAction.allCases.count)
}
