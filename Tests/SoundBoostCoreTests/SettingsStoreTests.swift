import Foundation
import Testing
@testable import SoundBoostCore

private func freshDefaults() -> UserDefaults {
    let name = "SoundBoostTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@Test func loadFallsBackToDefaultsOnMissingOrCorruptData() {
    let defaults = freshDefaults()
    let store = SettingsStore(defaults: defaults)
    #expect(store.load() == AudioSettings())

    defaults.set(Data("not json".utf8), forKey: SettingsStore.key)
    #expect(store.load() == AudioSettings())
}

@Test func saveThenLoadRoundTripsAndClampsTamperedValues() throws {
    let defaults = freshDefaults()
    let store = SettingsStore(defaults: defaults)
    var s = AudioSettings()
    s.boostDB = 9
    s.eqGains[3] = 4
    s.outputDeviceUID = "dev-1"
    store.save(s)
    #expect(store.load() == s)

    s.boostDB = 1_000
    defaults.set(try JSONEncoder().encode(s), forKey: SettingsStore.key)
    #expect(store.load().boostDB == AudioSettings.boostRange.upperBound)
}
