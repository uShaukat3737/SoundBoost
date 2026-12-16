import Foundation
import SoundBoostCore
import UniformTypeIdentifiers

/// Presets and headphone profiles: saving, deleting, importing, exporting.
extension AppModel {
    var isCustomPresetSelected: Bool {
        settings.customPresets.contains { $0.name == settings.presetName }
    }

    func selectPreset(named name: String) {
        settings.selectPreset(named: name)
    }

    func saveCurrentPreset(as name: String) {
        do {
            settings.customPresets = try PresetLibrary.adding(name: name, gains: currentTenBandGains, to: settings.customPresets)
            settings.presetName = CustomPreset.cleanName(name) ?? settings.presetName
            notice = nil
        } catch {
            notice = Self.message(for: error)
        }
    }

    func deleteSelectedPreset() {
        guard isCustomPresetSelected else { return }
        settings.customPresets = PresetLibrary.removing(settings.presetName, from: settings.customPresets)
        settings.presetName = Self.customPresetName
    }

    func exportPresets() {
        guard !settings.customPresets.isEmpty else { notice = String(localized: "No custom presets to export yet."); return }
        guard let url = SystemPanels.saveFile(name: "SoundBoost Presets.json", type: .json) else { return }
        do {
            try PresetLibrary.export(settings.customPresets).write(to: url, options: .atomic)
            notice = String(localized: "Exported \(settings.customPresets.count) presets.")
        } catch {
            Self.log.error("Preset export failed: \(error.localizedDescription, privacy: .public)")
            notice = String(localized: "Couldn't save the presets file.")
        }
    }

    func importPresets() {
        guard let url = SystemPanels.openFiles(types: [.json], multiple: false, prompt: String(localized: "Import")).first else { return }
        do {
            let incoming = try PresetLibrary.importPresets(try Data(contentsOf: url))
            settings.customPresets = PresetLibrary.merging(incoming, into: settings.customPresets)
            notice = String(localized: "Imported \(incoming.count) presets.")
        } catch {
            notice = Self.message(for: error)
        }
    }

    func saveProfile(named name: String) {
        do {
            settings.profiles = try ProfileLibrary.saving(name: name, from: settings, to: settings.profiles)
            notice = nil
        } catch ProfileLibrary.Error.full {
            notice = String(localized: "You have the maximum of \(ProfileLibrary.maxCount) profiles.")
        } catch {
            notice = String(localized: "Give the profile a name.")
        }
    }

    func loadProfile(_ profile: AudioProfile) {
        settings.applyProfile(profile)
        notice = String(localized: "Loaded \(profile.name).")
    }

    func deleteProfile(named name: String) {
        settings.profiles = ProfileLibrary.removing(name, from: settings.profiles)
    }

    func importHeadphoneProfile() {
        let types = [UTType.plainText, UTType(filenameExtension: "txt") ?? .plainText]
        guard let url = SystemPanels.openFiles(types: types, multiple: false, prompt: String(localized: "Use Profile")).first else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let name = Self.profileName(from: url)
            settings.headphoneProfile = try AutoEQParser.parse(text, name: name)
            settings.headphoneEQEnabled = true
            notice = nil
        } catch {
            notice = Self.message(for: error)
        }
    }

    func removeHeadphoneProfile() {
        settings.headphoneProfile = nil
    }

    /// "Sennheiser HD 600 ParametricEQ.txt" → "Sennheiser HD 600"; generic file names fall back to the folder name.
    static func profileName(from url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "ParametricEQ", with: "").trimmingCharacters(in: .whitespaces)
        return base.isEmpty ? url.deletingLastPathComponent().lastPathComponent : base
    }

    static func message(for error: Error) -> String {
        switch error {
        case PresetLibrary.Error.emptyName: return String(localized: "Give the preset a name.")
        case PresetLibrary.Error.builtInName: return String(localized: "That name belongs to a built-in preset.")
        case PresetLibrary.Error.full: return String(localized: "You have the maximum of \(CustomPreset.maxCount) presets.")
        case PresetLibrary.Error.unreadable: return String(localized: "That isn't a SoundBoost presets file.")
        case PresetLibrary.Error.tooLarge, AutoEQParser.Error.tooLarge: return String(localized: "That file is too large.")
        case AutoEQParser.Error.noFilters: return String(localized: "No EQ filters found. Use an AutoEq \"ParametricEQ.txt\" file.")
        default: return String(localized: "Couldn't read that file.")
        }
    }
}
