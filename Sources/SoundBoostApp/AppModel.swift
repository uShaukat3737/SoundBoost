import Foundation
import Observation
import os
import SoundBoostCore

enum HeadphoneListState: Equatable {
    case notLoaded, loading, ready, unavailable
}

enum EngineStatus: Equatable {
    case off, running, pausedForAirPlay, unsupportedOutput, failed(String)
}

/// Owns the settings and the audio engine. Every settings change is saved and pushed to the engine.
@MainActor
@Observable
final class AppModel {
    static let log = Logger(subsystem: "local.soundboost", category: "app")
    static let customPresetName = "Custom"

    var settings: AudioSettings {
        didSet { settingsChanged(from: oldValue) }
    }
    private(set) var devices: [OutputDevice] = []
    private(set) var status = EngineStatus.off
    /// A one-off problem from the last user action (import failed, etc.).
    var notice: String?
    let fileBoost = FileBoostJob()
    /// The online AutoEq headphone list.
    var autoEQCatalog: AutoEQCatalog?
    var headphoneListState = HeadphoneListState.notLoaded
    var audioApps: [AudioApp] = []
    /// The Advanced-mode tab; here so ⌘, can open Settings.
    var panelTab = PanelTab.sound
    @ObservationIgnored var audioGroups: [String: [AudioProcess]] = [:]
    @ObservationIgnored var appTimer: Timer?
    @ObservationIgnored var savedEQ: SavedEQ?
    /// Opens the menu bar panel; set by the status item.
    @ObservationIgnored var showWindow: (() -> Void)?
    /// While a shortcut is being recorded the hotkeys are off, so the old combination can be typed.
    var recordingHotkey: HotKeyAction? {
        didSet { applyHotKeys() }
    }

    @ObservationIgnored let engine = SystemAudioEngine()
    @ObservationIgnored private let store = SettingsStore()
    @ObservationIgnored private var observer: DeviceObserver?
    @ObservationIgnored let overlay = OverlayController()
    @ObservationIgnored private(set) var hotKeys: HotKeyCenter?

    init() {
        settings = store.load()
        devices = OutputDevices.all()
        observer = DeviceObserver { [weak self] in
            MainActor.assumeIsolated { self?.devicesChanged() }
        }
        hotKeys = HotKeyCenter { [weak self] action in self?.perform(action) }
        applyHotKeys()
        restart()
        startAppPolling()
    }

    func setBand(_ band: Int, gain: Float) {
        guard settings.eqGains.indices.contains(band) else { return }
        settings.eqGains[band] = gain
        settings.presetName = Self.customPresetName
    }

    func setBand31(_ band: Int, gain: Float) {
        guard settings.eqGains31.indices.contains(band) else { return }
        settings.eqGains31[band] = gain
        settings.presetName = Self.customPresetName
    }

    /// The current curve as 10 bands (presets are stored that way).
    var currentTenBandGains: [Float] {
        settings.eqMode == .ten ? settings.eqGains
            : EQCurve.resample(settings.eqGains31, from: AudioSettings.bandFrequencies31, to: AudioSettings.bandFrequencies)
    }

    func resetEffects() {
        let d = AudioSettings()
        var s = settings
        s.nightMode = d.nightMode; s.ambience = d.ambience; s.spatial = d.spatial; s.reverb = d.reverb
        s.delay = d.delay; s.width = d.width; s.clarity = d.clarity; s.multiband = d.multiband
        s.pitchEnabled = d.pitchEnabled; s.pitchSemitones = d.pitchSemitones; s.balance = d.balance
        s.phaseInvert = d.phaseInvert
        s.surround = d.surround
        settings = s
    }

    private func settingsChanged(from old: AudioSettings) {
        // Carry the curve across when switching EQ modes (didSet doesn't re-fire for this write).
        if settings.eqMode != old.eqMode {
            let f10 = AudioSettings.bandFrequencies, f31 = AudioSettings.bandFrequencies31
            if settings.eqMode == .thirtyOne {
                settings.eqGains31 = EQCurve.resample(old.eqGains, from: f10, to: f31)
            } else {
                settings.eqGains = EQCurve.resample(old.eqGains31, from: f31, to: f10)
            }
        }
        store.save(settings)
        if settings.hotkeysEnabled != old.hotkeysEnabled || settings.hotkeys != old.hotkeys { applyHotKeys() }
        let needsRestart = settings.enabled != old.enabled
            || settings.outputDeviceUID != old.outputDeviceUID
            || settings.allowUnsupportedOutput != old.allowUnsupportedOutput
            || (settings.appVolumes != old.appVolumes && appRoutingChanged())
        needsRestart ? restart() : engine.apply(settings)
    }

    private func devicesChanged() {
        devices = OutputDevices.all()
        guard settings.enabled else { return }
        let wanted = try? SystemAudioEngine.resolveOutput(settings.outputDeviceUID)
        if wanted != engine.activeOutputUID { restart() }
    }

    /// Starts, pauses or stops the engine to match the settings and the output device.
    func restart() {
        guard settings.enabled else {
            engine.stop()
            status = .off
            return
        }
        do {
            let uid = try SystemAudioEngine.resolveOutput(settings.outputDeviceUID)
            switch OutputCompatibility.check(uid: uid) {
            case .airPlay:
                engine.stop()
                status = .pausedForAirPlay
                return
            case .unsupported where !settings.allowUnsupportedOutput:
                engine.stop()
                status = .unsupportedOutput
                return
            default:
                try engine.start(outputUID: uid, settings: settings, appTaps: appTapPlan)
                status = .running
            }
        } catch {
            Self.log.error("Engine failed to start: \(String(describing: error), privacy: .public)")
            status = .failed(String(describing: error))
        }
    }
}
