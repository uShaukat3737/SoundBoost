import AppKit
import CoreAudio
import SoundBoostCore
import UniformTypeIdentifiers

/// Hotkeys, login item, sample rate, File Boost and uninstall.
extension AppModel {
    func perform(_ action: HotKeyAction) {
        guard action.changesSettings else { return showWindow?() ?? () }
        action.apply(to: &settings)
        if settings.playFeedback { overlay.playFeedback() }
        guard settings.showOverlay else { return }
        let boostLevel = Double(settings.boostDB / AudioSettings.boostRange.upperBound)
        switch action {
        case .togglePower:
            overlay.show(icon: settings.enabled ? "speaker.wave.3.fill" : "speaker.slash.fill",
                         title: settings.enabled ? String(localized: "SoundBoost on") : String(localized: "SoundBoost off"), level: nil)
        case .boostUp, .boostDown:
            overlay.show(icon: "speaker.wave.3.fill", title: String(format: String(localized: "Boost %d%%"), Int(AudioSettings.boostPercent(db: settings.boostDB).rounded())), level: boostLevel)
        case .toggleEQ:
            overlay.show(icon: "slider.vertical.3", title: settings.eqEnabled ? String(localized: "Equalizer on") : String(localized: "Equalizer off"), level: nil)
        case .nextPreset:
            overlay.show(icon: "slider.vertical.3", title: settings.presetName, level: nil)
        case .toggleSurround:
            overlay.show(icon: "dot.radiowaves.left.and.right",
                         title: settings.surround.enabled ? String(localized: "3D Surround on") : String(localized: "3D Surround off"), level: nil)
        case .showWindow:
            break
        }
    }

    var hotKeyConflicts: [HotKeyAction] { hotKeys?.conflicts ?? [] }

    func applyHotKeys() {
        let settings = settings
        hotKeys?.update(enabled: settings.hotkeysEnabled && recordingHotkey == nil) { settings.shortcut(for: $0) }
    }

    /// Stores a recorded shortcut, or explains why it can't be used.
    func setShortcut(_ shortcut: HotKeyAction.Shortcut, for action: HotKeyAction) {
        guard shortcut.isValid else {
            notice = String(localized: "Use ⌘, ⌃ or ⌥ together with the key.")
            return
        }
        if let other = settings.action(using: shortcut, except: action) {
            notice = String(localized: "\(shortcut.display) is already used for \(String(localized: String.LocalizationValue(other.title))).")
            return
        }
        notice = nil
        settings.hotkeys[action.rawValue] = shortcut.sameKeys(as: action.defaultShortcut) ? nil : shortcut
    }

    var startsAtLogin: Bool {
        get { LoginItem.isEnabled }
        set {
            do {
                try LoginItem.set(newValue)
                notice = nil
            } catch {
                Self.log.error("Login item change failed: \(error.localizedDescription, privacy: .public)")
                notice = String(localized: "macOS refused the login item change. Try moving SoundBoost to Applications.")
            }
        }
    }

    /// Output device whose rate the picker controls: the active one, or the default when paused.
    var rateDeviceID: AudioObjectID? {
        (engine.activeOutputUID ?? (try? SystemAudioEngine.resolveOutput(settings.outputDeviceUID)))
            .flatMap(OutputDevices.deviceID(forUID:))
    }

    var availableSampleRates: [Double] { rateDeviceID.map(SampleRates.available(for:)) ?? [] }
    var currentSampleRate: Double? { rateDeviceID.flatMap(SampleRates.current(of:)) }

    func setSampleRate(_ rate: Double) {
        guard let id = rateDeviceID else { return }
        do {
            try SampleRates.set(rate, on: id)
            restart()
            notice = nil
        } catch {
            Self.log.error("Sample rate change failed: \(String(describing: error), privacy: .public)")
            notice = String(localized: "The device didn't accept \(Int(rate)) Hz.")
        }
    }

    func chooseFilesToBoost() {
        let urls = SystemPanels.openFiles(types: [.audio, .movie], multiple: true, prompt: String(localized: "Boost"))
        fileBoost.start(urls, settings: settings)
    }

    /// Removes settings, the login item and permissions, moves the app to the Bin, and quits.
    func uninstall() {
        let detail = String(localized: "This removes SoundBoost's settings, login item and audio permission, then moves the app to the Bin.")
        guard SystemPanels.confirm(String(localized: "Uninstall SoundBoost?"), detail: detail, action: String(localized: "Uninstall")) else { return }
        engine.stop()
        if LoginItem.isEnabled { startsAtLogin = false }
        if let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
            resetPermissions(bundleID: id)
        }
        NSWorkspace.shared.recycle([Bundle.main.bundleURL]) { _, error in
            if let error { Self.log.error("Couldn't move app to Bin: \(error.localizedDescription, privacy: .public)") }
            Task { @MainActor in NSApplication.shared.terminate(nil) }
        }
    }

    private func resetPermissions(bundleID: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", "All", bundleID]
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            Self.log.error("tccutil failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
