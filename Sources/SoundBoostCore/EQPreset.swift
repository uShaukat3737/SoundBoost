/// Built-in EQ curves, gains in dB for the bands in `AudioSettings.bandFrequencies`.
public struct EQPreset: Equatable, Sendable, Identifiable {
    public let name: String
    public let gains: [Float]
    public var id: String { name }

    public static let all: [EQPreset] = [
        EQPreset(name: "Flat", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        EQPreset(name: "Bass Boost", gains: [7, 6, 4, 2, 0, 0, 0, 0, 0, 0]),
        EQPreset(name: "Bass Reducer", gains: [-6, -5, -3, -1, 0, 0, 0, 0, 0, 0]),
        EQPreset(name: "Treble Boost", gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6]),
        EQPreset(name: "Vocal", gains: [-2, -2, -1, 1, 3, 4, 3, 1, 0, -1]),
        EQPreset(name: "Podcast", gains: [-6, -4, -1, 1, 3, 4, 3, 1, -1, -3]),
        EQPreset(name: "Rock", gains: [5, 4, 2, -1, -2, -1, 1, 3, 4, 4]),
        EQPreset(name: "Pop", gains: [-1, 1, 3, 4, 3, 0, -1, -1, 1, 2]),
        EQPreset(name: "Jazz", gains: [3, 2, 1, 2, -1, -1, 0, 1, 2, 3]),
        EQPreset(name: "Classical", gains: [4, 3, 2, 1, -1, -1, 0, 2, 3, 4]),
        EQPreset(name: "Electronic", gains: [5, 4, 1, 0, -2, 1, 0, 1, 4, 5]),
        EQPreset(name: "Loudness", gains: [6, 4, 0, 0, -2, 0, -1, -2, 4, 2]),
    ]

    public static func named(_ name: String) -> EQPreset? {
        all.first { $0.name == name }
    }
}
