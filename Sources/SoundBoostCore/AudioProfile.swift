import Foundation

/// A saved snapshot of the whole sound setup (boost, EQ, headphone EQ, effects, surround).
public struct AudioProfile: Codable, Equatable, Sendable, Identifiable {
    public var name: String
    /// Only the sound fields are meaningful; everything else is left at defaults.
    public var sound: AudioSettings
    public var id: String { name }

    public init(name: String, sound: AudioSettings) {
        self.name = name
        self.sound = sound
    }
}

public enum ProfileLibrary {
    public enum Error: Swift.Error, Equatable { case emptyName, full }

    public static let maxCount = 50

    /// Saves the current sound as a profile, replacing one with the same name (case-insensitive).
    public static func saving(name: String, from settings: AudioSettings, to profiles: [AudioProfile]) throws -> [AudioProfile] {
        guard let clean = CustomPreset.cleanName(name) else { throw Error.emptyName }
        var result = removing(clean, from: profiles)
        guard result.count < maxCount else { throw Error.full }
        var sound = AudioSettings()
        sound.adoptSound(from: settings)
        result.append(AudioProfile(name: clean, sound: sound))
        return result
    }

    public static func removing(_ name: String, from profiles: [AudioProfile]) -> [AudioProfile] {
        profiles.filter { $0.name.caseInsensitiveCompare(name) != .orderedSame }
    }
}

extension AudioSettings {
    public mutating func applyProfile(_ profile: AudioProfile) {
        adoptSound(from: profile.sound.clamped())
    }

    /// Copies the sound fields only; output device, presets, profiles and app settings stay as they are.
    mutating func adoptSound(from o: AudioSettings) {
        boostDB = o.boostDB; preampDB = o.preampDB
        eqEnabled = o.eqEnabled; eqMode = o.eqMode; eqGains = o.eqGains; eqGains31 = o.eqGains31; presetName = o.presetName
        headphoneEQEnabled = o.headphoneEQEnabled; headphoneProfile = o.headphoneProfile
        nightMode = o.nightMode; ambience = o.ambience; spatial = o.spatial; reverb = o.reverb; delay = o.delay
        width = o.width; clarity = o.clarity; multiband = o.multiband
        pitchEnabled = o.pitchEnabled; pitchSemitones = o.pitchSemitones; balance = o.balance; phaseInvert = o.phaseInvert
        surround = o.surround
    }
}
