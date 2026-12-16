import Foundation

/// Parses AutoEq / Equalizer APO "ParametricEQ.txt" headphone profiles:
///
///     Preamp: -6.4 dB
///     Filter 1: ON LSC Fc 105 Hz Gain 6.2 dB Q 0.70
///     Filter 2: ON PK Fc 2430 Hz Gain 3.4 dB Q 1.81
///
/// Unknown lines and disabled filters are skipped. Values are clamped by `HeadphoneProfile.clamped()`.
public enum AutoEQParser {
    public enum Error: Swift.Error, Equatable {
        case noFilters
        case tooLarge
    }

    public static let maxBytes = 64 * 1_024
    static let defaultQ: Float = 0.71
    static let kinds: [String: ParametricFilter.Kind] = [
        "PK": .peak, "PEQ": .peak, "LSC": .lowShelf, "LS": .lowShelf, "HSC": .highShelf, "HS": .highShelf,
    ]

    public static func parse(_ text: String, name: String) throws -> HeadphoneProfile {
        guard text.utf8.count <= maxBytes else { throw Error.tooLarge }
        var preamp: Float = 0
        var filters: [ParametricFilter] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
            if tokens.first?.lowercased() == "preamp:", let value = number(after: "Preamp:", in: tokens) {
                preamp = value
            } else if let filter = filter(from: tokens) {
                filters.append(filter)
            }
        }
        guard !filters.isEmpty else { throw Error.noFilters }
        return HeadphoneProfile(name: name, preamp: preamp, filters: filters).clamped()
    }

    /// `Filter N: ON <TYPE> Fc <f> Hz Gain <g> dB [Q <q>]`
    static func filter(from tokens: [String]) -> ParametricFilter? {
        guard tokens.first?.lowercased() == "filter",
              let on = tokens.firstIndex(where: { $0.uppercased() == "ON" }),
              on + 1 < tokens.count,
              let kind = kinds[tokens[on + 1].uppercased()],
              let frequency = number(after: "Fc", in: tokens),
              let gain = number(after: "Gain", in: tokens) else { return nil }
        let q = number(after: "Q", in: tokens) ?? defaultQ
        guard frequency.isFinite, gain.isFinite, q.isFinite else { return nil }
        return ParametricFilter(kind: kind, frequency: frequency, gain: gain, q: q)
    }

    static func number(after label: String, in tokens: [String]) -> Float? {
        guard let index = tokens.firstIndex(where: { $0.caseInsensitiveCompare(label) == .orderedSame }),
              index + 1 < tokens.count else { return nil }
        return Float(tokens[index + 1])
    }
}
