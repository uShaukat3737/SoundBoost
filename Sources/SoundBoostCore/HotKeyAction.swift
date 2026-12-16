/// What a global hotkey does, independent of how the key is registered.
public enum HotKeyAction: String, CaseIterable, Sendable {
    case togglePower, boostUp, boostDown, toggleEQ, nextPreset, toggleSurround, showWindow

    public static let boostStepDB: Float = 1.5

    public struct Shortcut: Codable, Equatable, Sendable {
        /// Carbon virtual key code (kVK_*).
        public let keyCode: UInt32
        /// Carbon modifier mask (cmdKey | controlKey ...).
        public let modifiers: UInt32
        /// The key's label as typed when recorded ("B", "=", "F5").
        public let key: String

        public init(keyCode: UInt32, modifiers: UInt32, key: String) {
            self.keyCode = keyCode
            self.modifiers = modifiers
            self.key = key
        }

        /// Shift alone isn't enough: it would swallow ordinary typing.
        public var isValid: Bool {
            modifiers & (HotKeyAction.cmdKey | HotKeyAction.controlKey | HotKeyAction.optionKey) != 0 && !key.isEmpty
        }

        public var display: String {
            let symbols: [(UInt32, String)] = [(HotKeyAction.controlKey, "⌃"), (HotKeyAction.optionKey, "⌥"),
                                               (HotKeyAction.shiftKey, "⇧"), (HotKeyAction.cmdKey, "⌘")]
            return symbols.filter { modifiers & $0.0 != 0 }.map(\.1).joined() + key.uppercased()
        }

        /// Same key combination, whatever the label says.
        public func sameKeys(as other: Shortcut) -> Bool {
            keyCode == other.keyCode && modifiers == other.modifiers
        }
    }

    // Carbon constants, spelled out so the core library doesn't import Carbon.
    public static let cmdKey: UInt32 = 0x0100
    public static let shiftKey: UInt32 = 0x0200
    public static let optionKey: UInt32 = 0x0800
    public static let controlKey: UInt32 = 0x1000
    static let keyB: UInt32 = 11, keyE: UInt32 = 14, keyEqual: UInt32 = 24, keyMinus: UInt32 = 27, keyP: UInt32 = 35, keyS: UInt32 = 1, keyO: UInt32 = 31

    public var defaultShortcut: Shortcut {
        let mods = Self.cmdKey | Self.controlKey
        switch self {
        case .togglePower: return Shortcut(keyCode: Self.keyB, modifiers: mods, key: "B")
        case .boostUp: return Shortcut(keyCode: Self.keyEqual, modifiers: mods, key: "=")
        case .boostDown: return Shortcut(keyCode: Self.keyMinus, modifiers: mods, key: "-")
        case .toggleEQ: return Shortcut(keyCode: Self.keyE, modifiers: mods, key: "E")
        case .nextPreset: return Shortcut(keyCode: Self.keyP, modifiers: mods, key: "P")
        case .toggleSurround: return Shortcut(keyCode: Self.keyS, modifiers: mods, key: "S")
        case .showWindow: return Shortcut(keyCode: Self.keyO, modifiers: mods, key: "O")
        }
    }

    public var title: String {
        switch self {
        case .togglePower: return "Turn SoundBoost on/off"
        case .boostUp: return "Boost up"
        case .boostDown: return "Boost down"
        case .toggleEQ: return "Equalizer on/off"
        case .nextPreset: return "Next EQ preset"
        case .toggleSurround: return "3D Surround on/off"
        case .showWindow: return "Show SoundBoost window"
        }
    }

    public func apply(to settings: inout AudioSettings) {
        switch self {
        case .togglePower: settings.enabled.toggle()
        case .toggleEQ: settings.eqEnabled.toggle()
        case .boostUp: settings.boostDB = clamp(settings.boostDB + Self.boostStepDB, to: AudioSettings.boostRange)
        case .boostDown: settings.boostDB = clamp(settings.boostDB - Self.boostStepDB, to: AudioSettings.boostRange)
        case .nextPreset: settings.selectNextPreset()
        case .toggleSurround: settings.surround.enabled.toggle()
        case .showWindow: break
        }
    }

    /// False for actions that only drive the UI.
    public var changesSettings: Bool { self != .showWindow }
}

extension AudioSettings {
    public func shortcut(for action: HotKeyAction) -> HotKeyAction.Shortcut {
        hotkeys[action.rawValue] ?? action.defaultShortcut
    }

    /// Another action whose current shortcut is the same key combination.
    public func action(using shortcut: HotKeyAction.Shortcut, except: HotKeyAction) -> HotKeyAction? {
        HotKeyAction.allCases.first { $0 != except && self.shortcut(for: $0).sameKeys(as: shortcut) }
    }

    /// Keeps overrides that are valid, name a real action and don't clash with another action's shortcut.
    func clampedHotkeys() -> [String: HotKeyAction.Shortcut] {
        var effective = Dictionary(uniqueKeysWithValues: HotKeyAction.allCases.map { ($0, $0.defaultShortcut) })
        var kept: [String: HotKeyAction.Shortcut] = [:]
        for action in HotKeyAction.allCases {
            guard let wanted = hotkeys[action.rawValue], wanted.isValid,
                  !effective.contains(where: { $0.key != action && $0.value.sameKeys(as: wanted) }) else { continue }
            effective[action] = wanted
            kept[action.rawValue] = wanted
        }
        return kept
    }

    /// Built-in presets first, then the user's.
    public var allPresets: [(name: String, gains: [Float])] {
        EQPreset.all.map { ($0.name, $0.gains) } + customPresets.map { ($0.name, $0.gains) }
    }

    /// Selects a preset by name; unknown names are ignored.
    public mutating func selectPreset(named name: String) {
        guard let preset = allPresets.first(where: { $0.name == name }) else { return }
        presetName = preset.name
        eqGains = Self.clampedGains(preset.gains)
        eqGains31 = EQCurve.resample(eqGains, from: Self.bandFrequencies, to: Self.bandFrequencies31)
    }

    mutating func selectNextPreset() {
        let presets = allPresets
        let next = presets.firstIndex { $0.name == presetName }.map { ($0 + 1) % presets.count } ?? 0
        selectPreset(named: presets[next].name)
    }
}
