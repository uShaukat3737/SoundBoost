import Foundation

/// Converts EQ curves between band layouts (10 ↔ 31 bands).
public enum EQCurve {
    /// Linear interpolation on log-frequency; points outside the source range take the nearest end value.
    public static func resample(_ gains: [Float], from source: [Float], to target: [Float]) -> [Float] {
        guard gains.count == source.count, let first = source.first, let last = source.last else {
            return [Float](repeating: 0, count: target.count)
        }
        return target.map { f in
            if f <= first { return gains[0] }
            if f >= last { return gains[gains.count - 1] }
            guard let upper = source.firstIndex(where: { $0 >= f }) else { return gains[gains.count - 1] }
            if source[upper] == f { return gains[upper] }
            let lower = upper - 1
            let t = (logf(f) - logf(source[lower])) / (logf(source[upper]) - logf(source[lower]))
            return gains[lower] + t * (gains[upper] - gains[lower])
        }
    }
}

public enum EQMode: String, Codable, Sendable, CaseIterable {
    case ten, thirtyOne
}
