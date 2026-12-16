import Foundation
/// An on/off effect with a 0...1 intensity.
public struct EffectSetting: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var amount: Float

    public init(enabled: Bool = false, amount: Float = 0.5) {
        self.enabled = enabled
        self.amount = amount
    }

    func clamped() -> EffectSetting {
        EffectSetting(enabled: enabled, amount: clamp(amount, to: 0...1))
    }
}

/// Everything the user can change. Persisted as JSON, so always `clamped()` after decoding.
public struct AudioSettings: Codable, Equatable, Sendable {
    public static let bandCount = 10
    public static let bandFrequencies: [Float] = [32, 64, 125, 250, 500, 1_000, 2_000, 4_000, 8_000, 16_000]
    public static let bandCount31 = 31
    public static let bandFrequencies31: [Float] = [
        20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160, 200, 250, 315, 400, 500, 630,
        800, 1_000, 1_250, 1_600, 2_000, 2_500, 3_150, 4_000, 5_000, 6_300, 8_000, 10_000, 12_500, 16_000, 20_000,
    ]
    /// VLC-style percent: level = (percent / 100)³, so 200% is 8× the level (+18.06 dB).
    static let percentDBPerDecade: Float = 60
    public static let boostPercentRange: ClosedRange<Float> = 100...200
    public static let boostRange: ClosedRange<Float> = 0...(percentDBPerDecade * log10(2))
    public static let eqGainRange: ClosedRange<Float> = -12...12
    public static let pitchRange: ClosedRange<Float> = -12...12
    public static let balanceRange: ClosedRange<Float> = -1...1
    public static let preampRange: ClosedRange<Float> = -12...12
    public static let appVolumeRange: ClosedRange<Float> = 0...1.5
    static let maxAppSettings = 200

    public static func boostDB(percent: Float) -> Float {
        let p = percent.isNaN ? boostPercentRange.lowerBound : clamp(percent, to: boostPercentRange)
        return clamp(percentDBPerDecade * log10(p / 100), to: boostRange)
    }

    public static func boostPercent(db: Float) -> Float {
        let d = db.isNaN ? boostRange.lowerBound : clamp(db, to: boostRange)
        return clamp(100 * pow(10, d / percentDBPerDecade), to: boostPercentRange)
    }

    public var enabled = true
    public var boostDB: Float = 6
    public var eqEnabled = true
    public var eqGains = [Float](repeating: 0, count: bandCount)
    public var presetName = "Flat"
    public var nightMode = EffectSetting()
    public var ambience = EffectSetting()
    public var spatial = EffectSetting()
    public var reverb = EffectSetting(amount: 0.3)
    public var delay = EffectSetting(amount: 0.3)
    public var width = EffectSetting()
    public var pitchEnabled = false
    public var pitchSemitones: Float = 0
    public var balance: Float = 0
    /// nil means "follow the macOS default output device".
    public var outputDeviceUID: String?

    public var clarity = EffectSetting()
    public var multiband = EffectSetting()
    public var phaseInvert = false
    public var headphoneEQEnabled = true
    public var headphoneProfile: HeadphoneProfile?
    public var customPresets: [CustomPreset] = []
    public var hotkeysEnabled = true
    public var showOverlay = true
    public var playFeedback = false
    public var sleepWhenIdle = true
    public var allowUnsupportedOutput = false
    public var preampDB: Float = 0
    public var eqMode = EQMode.ten
    public var eqGains31 = [Float](repeating: 0, count: bandCount31)
    public var surround = SurroundSettings()
    public var profiles: [AudioProfile] = []
    /// Per-app volume by bundle ID; 1 = unchanged.
    public var appVolumes: [String: Float] = [:]
    /// EQ preset name by bundle ID, used while `autoSwitchEQ` is on.
    public var appPresets: [String: String] = [:]
    public var autoSwitchEQ = false
    /// Hotkey overrides by `HotKeyAction` raw value; missing actions use their default.
    public var hotkeys: [String: HotKeyAction.Shortcut] = [:]
    /// Zen shows only `zenCards`; Advanced shows every tab.
    public var zenMode = false
    public var zenCards = ZenLayout.defaultCards.map(\.rawValue)

    public init() {}
}

extension AudioSettings {
    private enum CodingKeys: String, CodingKey {
        case enabled, boostDB, eqEnabled, eqGains, presetName, nightMode, ambience, spatial, reverb, delay, width
        case pitchEnabled, pitchSemitones, balance, outputDeviceUID, clarity, multiband, phaseInvert
        case headphoneEQEnabled, headphoneProfile, customPresets, hotkeysEnabled, showOverlay, playFeedback
        case sleepWhenIdle, allowUnsupportedOutput, preampDB, eqMode, eqGains31, surround, profiles, appVolumes, appPresets, autoSwitchEQ, hotkeys, zenMode, zenCards
    }

    /// Every key is optional so settings saved by older versions keep their values
    /// and simply take defaults for anything added since.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AudioSettings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) throws -> T {
            try c.decodeIfPresent(T.self, forKey: key) ?? fallback
        }
        enabled = try value(.enabled, d.enabled)
        boostDB = try value(.boostDB, d.boostDB)
        eqEnabled = try value(.eqEnabled, d.eqEnabled)
        eqGains = try value(.eqGains, d.eqGains)
        presetName = try value(.presetName, d.presetName)
        nightMode = try value(.nightMode, d.nightMode)
        ambience = try value(.ambience, d.ambience)
        spatial = try value(.spatial, d.spatial)
        reverb = try value(.reverb, d.reverb)
        delay = try value(.delay, d.delay)
        width = try value(.width, d.width)
        pitchEnabled = try value(.pitchEnabled, d.pitchEnabled)
        pitchSemitones = try value(.pitchSemitones, d.pitchSemitones)
        balance = try value(.balance, d.balance)
        outputDeviceUID = try c.decodeIfPresent(String.self, forKey: .outputDeviceUID)
        clarity = try value(.clarity, d.clarity)
        multiband = try value(.multiband, d.multiband)
        phaseInvert = try value(.phaseInvert, d.phaseInvert)
        headphoneEQEnabled = try value(.headphoneEQEnabled, d.headphoneEQEnabled)
        headphoneProfile = try c.decodeIfPresent(HeadphoneProfile.self, forKey: .headphoneProfile)
        customPresets = try value(.customPresets, d.customPresets)
        hotkeysEnabled = try value(.hotkeysEnabled, d.hotkeysEnabled)
        showOverlay = try value(.showOverlay, d.showOverlay)
        playFeedback = try value(.playFeedback, d.playFeedback)
        sleepWhenIdle = try value(.sleepWhenIdle, d.sleepWhenIdle)
        allowUnsupportedOutput = try value(.allowUnsupportedOutput, d.allowUnsupportedOutput)
        preampDB = try value(.preampDB, d.preampDB)
        eqMode = try value(.eqMode, d.eqMode)
        eqGains31 = try value(.eqGains31, d.eqGains31)
        surround = try value(.surround, d.surround)
        profiles = try value(.profiles, d.profiles)
        appVolumes = try value(.appVolumes, d.appVolumes)
        appPresets = try value(.appPresets, d.appPresets)
        autoSwitchEQ = try value(.autoSwitchEQ, d.autoSwitchEQ)
        hotkeys = try value(.hotkeys, d.hotkeys)
        zenMode = try value(.zenMode, d.zenMode)
        zenCards = try value(.zenCards, d.zenCards)
    }
}

extension AudioSettings {

    public func clamped() -> AudioSettings {
        var c = self
        c.boostDB = clamp(boostDB, to: Self.boostRange)
        c.preampDB = clamp(preampDB, to: Self.preampRange)
        c.surround = surround.clamped()
        c.hotkeys = clampedHotkeys()
        c.zenCards = ZenLayout.sanitized(zenCards)
        c.profiles = Array(profiles.prefix(ProfileLibrary.maxCount))
        c.appVolumes = Dictionary(uniqueKeysWithValues: appVolumes.filter { $0.value.isFinite }.sorted { $0.key < $1.key }
            .prefix(Self.maxAppSettings).map { ($0.key, clamp($0.value, to: Self.appVolumeRange)) })
        c.appPresets = Dictionary(uniqueKeysWithValues: appPresets.filter { !$0.key.isEmpty && !$0.value.isEmpty }
            .sorted { $0.key < $1.key }.prefix(Self.maxAppSettings).map { ($0.key, $0.value) })
        c.eqGains = Self.clampedGains(eqGains)
        c.eqGains31 = Self.clampedGains(eqGains31, count: Self.bandCount31)
        c.pitchSemitones = clamp(pitchSemitones, to: Self.pitchRange)
        c.balance = clamp(balance, to: Self.balanceRange)
        c.nightMode = nightMode.clamped()
        c.ambience = ambience.clamped()
        c.spatial = spatial.clamped()
        c.reverb = reverb.clamped()
        c.delay = delay.clamped()
        c.width = width.clamped()
        c.clarity = clarity.clamped()
        c.multiband = multiband.clamped()
        c.customPresets = CustomPreset.sanitized(customPresets)
        c.headphoneProfile = headphoneProfile?.clamped()
        return c
    }

    /// Exactly `bandCount` gains, each in range; missing bands are 0 dB.
    static func clampedGains(_ gains: [Float], count: Int = bandCount) -> [Float] {
        (0..<count).map { i in i < gains.count ? clamp(gains[i], to: eqGainRange) : 0 }
    }
}

/// Clamps to range; NaN and ±infinity collapse to the value nearest zero inside the range.
func clamp(_ value: Float, to range: ClosedRange<Float>) -> Float {
    guard value.isFinite else { return clamp(0, to: range) }
    return min(max(value, range.lowerBound), range.upperBound)
}
