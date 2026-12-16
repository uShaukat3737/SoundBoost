import Foundation

/// Adding, removing, importing and exporting user EQ presets. Imported files are untrusted.
public enum PresetLibrary {
    public enum Error: Swift.Error, Equatable {
        case emptyName, builtInName, full, unreadable, tooLarge
    }

    public static let maxImportBytes = 256 * 1_024
    static let format = "soundboost-presets"
    static let version = 1

    private struct File: Codable {
        var format: String
        var version: Int
        var presets: [CustomPreset]
    }

    /// Adds a preset, replacing one with the same name (case-insensitive).
    public static func adding(name: String, gains: [Float], to presets: [CustomPreset]) throws -> [CustomPreset] {
        guard let clean = CustomPreset.cleanName(name) else { throw Error.emptyName }
        guard !isBuiltIn(clean) else { throw Error.builtInName }
        var result = removing(clean, from: presets)
        guard result.count < CustomPreset.maxCount else { throw Error.full }
        result.append(CustomPreset(name: clean, gains: AudioSettings.clampedGains(gains)))
        return result
    }

    public static func removing(_ name: String, from presets: [CustomPreset]) -> [CustomPreset] {
        presets.filter { $0.name.caseInsensitiveCompare(name) != .orderedSame }
    }

    public static func isBuiltIn(_ name: String) -> Bool {
        EQPreset.all.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    public static func export(_ presets: [CustomPreset]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(File(format: format, version: version, presets: presets))
    }

    /// Validates and sanitizes an exported file. Built-in names are dropped.
    public static func importPresets(_ data: Data) throws -> [CustomPreset] {
        guard data.count <= maxImportBytes else { throw Error.tooLarge }
        guard let file = try? JSONDecoder().decode(File.self, from: data),
              file.format == format, file.version <= version else { throw Error.unreadable }
        return CustomPreset.sanitized(file.presets).filter { !isBuiltIn($0.name) }
    }

    /// Imported presets win over existing ones with the same name; the total stays capped.
    public static func merging(_ incoming: [CustomPreset], into existing: [CustomPreset]) -> [CustomPreset] {
        let kept = existing.filter { old in !incoming.contains { $0.name.caseInsensitiveCompare(old.name) == .orderedSame } }
        return CustomPreset.sanitized(kept + incoming)
    }
}
