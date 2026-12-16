import AppKit
import SoundBoostCore

/// A running app that has opened audio, for the Apps tab.
struct AudioApp: Identifiable, Equatable {
    let bundleID: String
    let name: String
    let icon: NSImage?
    var id: String { bundleID }
}

extension AppModel {
    static let appPollSeconds: TimeInterval = 2

    func startAppPolling() {
        refreshApps()
        appTimer = Timer.scheduledTimer(withTimeInterval: Self.appPollSeconds, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshApps() }
        }
    }

    /// Re-reads which apps have audio and re-taps when the set of separately-handled processes changed.
    // ponytail: polling + a full engine restart on change; a short glitch when a tapped app spawns a helper.
    func refreshApps() {
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
        let ids = Set(running.compactMap(\.bundleIdentifier)).union(settings.appVolumes.keys).union(settings.appPresets.keys)
        audioGroups = AppGrouping.group(AudioProcesses.all(), appIDs: Array(ids))
        audioApps = running.compactMap { app -> AudioApp? in
            guard let id = app.bundleIdentifier, audioGroups[id] != nil else { return nil }
            return AudioApp(bundleID: id, name: app.localizedName ?? id, icon: app.icon)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if appRoutingChanged() { restart() }
        playingAppsChanged()
    }

    var appTapPlan: [AppTap] {
        AppTapPlan.taps(volumes: settings.appVolumes, groups: audioGroups)
    }

    func appRoutingChanged() -> Bool {
        guard engine.isRunning else { return false }
        let plan = appTapPlan
        return plan.map(\.appID) != engine.appTaps.map(\.appID) || plan.map(\.processes) != engine.appTaps.map(\.processes)
    }

    func volume(for app: AudioApp) -> Float {
        settings.appVolumes[app.bundleID] ?? 1
    }

    func setVolume(_ volume: Float, for app: AudioApp) {
        settings.appVolumes[app.bundleID] = volume == 1 ? nil : volume
    }
}

/// The EQ the user had before an app rule took over, restored when no rule applies.
struct SavedEQ {
    let presetName: String
    let gains: [Float]
    let gains31: [Float]
}

extension AppModel {
    func playingAppsChanged() {
        guard settings.autoSwitchEQ else {
            savedEQ = nil
            return
        }
        let playing = audioGroups.filter { $0.value.contains(where: \.isPlaying) }.map(\.key)
        let wanted = AppPresetRules.preset(playing: playing, frontmost: NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
                                           rules: settings.appPresets, available: Set(settings.allPresets.map(\.name)))
        if let wanted {
            if savedEQ == nil {
                savedEQ = SavedEQ(presetName: settings.presetName, gains: settings.eqGains, gains31: settings.eqGains31)
            }
            if wanted != settings.presetName { settings.selectPreset(named: wanted) }
        } else if let saved = savedEQ {
            savedEQ = nil
            settings.presetName = saved.presetName
            settings.eqGains = saved.gains
            settings.eqGains31 = saved.gains31
        }
    }

    func preset(for app: AudioApp) -> String? {
        settings.appPresets[app.bundleID]
    }

    func setPreset(_ name: String?, for app: AudioApp) {
        settings.appPresets[app.bundleID] = name
    }
}
