import Foundation
import os

/// Persists `AudioSettings` as JSON in UserDefaults.
public struct SettingsStore: @unchecked Sendable {
    public static let key = "audioSettings.v1"
    private static let log = Logger(subsystem: "local.soundboost", category: "settings")

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AudioSettings {
        guard let data = defaults.data(forKey: Self.key) else { return AudioSettings() }
        do {
            return try JSONDecoder().decode(AudioSettings.self, from: data).clamped()
        } catch {
            Self.log.error("Saved settings unreadable, using defaults: \(error.localizedDescription, privacy: .public)")
            return AudioSettings()
        }
    }

    public func save(_ settings: AudioSettings) {
        do {
            defaults.set(try JSONEncoder().encode(settings), forKey: Self.key)
        } catch {
            Self.log.error("Could not save settings: \(error.localizedDescription, privacy: .public)")
        }
    }
}
