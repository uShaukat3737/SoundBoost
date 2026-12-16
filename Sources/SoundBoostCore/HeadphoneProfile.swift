import Foundation

/// One parametric EQ filter, as used by AutoEq headphone profiles.
public struct ParametricFilter: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case peak, lowShelf, highShelf
    }

    public var kind: Kind
    public var frequency: Float
    public var gain: Float
    public var q: Float

    public init(kind: Kind, frequency: Float, gain: Float, q: Float) {
        self.kind = kind
        self.frequency = frequency
        self.gain = gain
        self.q = q
    }
}

/// A headphone correction curve (preamp + filters) applied before the user's EQ.
public struct HeadphoneProfile: Codable, Equatable, Sendable {
    public var name: String
    public var preamp: Float
    public var filters: [ParametricFilter]

    public init(name: String, preamp: Float, filters: [ParametricFilter]) {
        self.name = name
        self.preamp = preamp
        self.filters = filters
    }
}

/// A user-saved EQ curve.
public struct CustomPreset: Codable, Equatable, Sendable, Identifiable {
    public var name: String
    public var gains: [Float]
    public var id: String { name }

    public init(name: String, gains: [Float]) {
        self.name = name
        self.gains = gains
    }
}

extension ParametricFilter {
    public static let frequencyRange: ClosedRange<Float> = 20...20_000
    public static let gainRange: ClosedRange<Float> = -20...20
    public static let qRange: ClosedRange<Float> = 0.1...10

    func clamped() -> ParametricFilter {
        ParametricFilter(kind: kind,
                         frequency: clamp(frequency, to: Self.frequencyRange),
                         gain: clamp(gain, to: Self.gainRange),
                         q: clamp(q, to: Self.qRange))
    }
}

extension HeadphoneProfile {
    /// AUNBandEQ supports at most 16 bands.
    public static let maxFilters = 16
    public static let preampRange: ClosedRange<Float> = -30...10
    public static let untitled = "Headphones"

    func clamped() -> HeadphoneProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return HeadphoneProfile(name: trimmed.isEmpty ? Self.untitled : String(trimmed.prefix(CustomPreset.maxNameLength * 2)),
                                preamp: clamp(preamp, to: Self.preampRange),
                                filters: filters.prefix(Self.maxFilters).map { $0.clamped() })
    }
}

extension CustomPreset {
    public static let maxNameLength = 40
    public static let maxCount = 100

    /// Trimmed, length-limited name; nil when nothing usable is left.
    public static func cleanName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(maxNameLength))
    }

    /// Drops unnamed and duplicate (case-insensitive) presets, fixes gains, caps the count.
    static func sanitized(_ presets: [CustomPreset]) -> [CustomPreset] {
        var seen = Set<String>()
        var result: [CustomPreset] = []
        for preset in presets {
            guard let name = cleanName(preset.name), seen.insert(name.lowercased()).inserted else { continue }
            result.append(CustomPreset(name: name, gains: AudioSettings.clampedGains(preset.gains)))
            if result.count == maxCount { break }
        }
        return result
    }
}
