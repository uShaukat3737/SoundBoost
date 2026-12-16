import Foundation
import Testing
@testable import SoundBoostCore

private let cmd = HotKeyAction.cmdKey, ctrl = HotKeyAction.controlKey
private let opt = HotKeyAction.optionKey, shift = HotKeyAction.shiftKey

@Test func shortcutsDefaultUntilOverriddenAndDisplayInMacOrder() {
    var s = AudioSettings()
    #expect(s.shortcut(for: .togglePower).display == "⌃⌘B")
    let custom = HotKeyAction.Shortcut(keyCode: 40, modifiers: cmd | opt | shift | ctrl, key: "K")
    #expect(custom.display == "⌃⌥⇧⌘K")
    s.hotkeys[HotKeyAction.togglePower.rawValue] = custom
    #expect(s.shortcut(for: .togglePower) == custom)
    #expect(s.shortcut(for: .boostUp).display == "⌃⌘=")
}

@Test func shortcutsNeedARealModifier() {
    #expect(!HotKeyAction.Shortcut(keyCode: 11, modifiers: 0, key: "B").isValid)
    #expect(!HotKeyAction.Shortcut(keyCode: 11, modifiers: shift, key: "B").isValid)
    #expect(!HotKeyAction.Shortcut(keyCode: 11, modifiers: cmd, key: "").isValid)
    #expect(HotKeyAction.Shortcut(keyCode: 11, modifiers: opt | shift, key: "B").isValid)
}

@Test func conflictsAreFoundAgainstEffectiveShortcuts() {
    var s = AudioSettings()
    let eqDefault = HotKeyAction.toggleEQ.defaultShortcut
    #expect(s.action(using: eqDefault, except: .togglePower) == .toggleEQ)
    #expect(s.action(using: eqDefault, except: .toggleEQ) == nil)
    s.hotkeys[HotKeyAction.toggleEQ.rawValue] = HotKeyAction.Shortcut(keyCode: 40, modifiers: cmd | opt, key: "K")
    #expect(s.action(using: eqDefault, except: .togglePower) == nil)
}

@Test func clampDropsInvalidUnknownAndDuplicateOverrides() throws {
    var s = AudioSettings()
    let good = HotKeyAction.Shortcut(keyCode: 40, modifiers: cmd | opt, key: "K")
    s.hotkeys = [
        HotKeyAction.togglePower.rawValue: good,
        HotKeyAction.boostUp.rawValue: good,  // same as togglePower → dropped
        HotKeyAction.boostDown.rawValue: HotKeyAction.Shortcut(keyCode: 1, modifiers: 0, key: "S"),
        HotKeyAction.toggleEQ.rawValue: HotKeyAction.nextPreset.defaultShortcut,  // clashes with a default → dropped
        "noSuchAction": good,
    ]
    #expect(s.clamped().hotkeys == [HotKeyAction.togglePower.rawValue: good])
    let old = try JSONDecoder().decode(AudioSettings.self, from: Data(#"{"boostDB": 3}"#.utf8))
    #expect(old.hotkeys.isEmpty)
}

@Test func showWindowHotkeyChangesNoSettings() {
    #expect(HotKeyAction.showWindow.defaultShortcut.display == "⌃⌘O")
    var s = AudioSettings()
    s.boostDB = 4
    let before = s
    HotKeyAction.showWindow.apply(to: &s)
    #expect(s == before)
    #expect(!HotKeyAction.showWindow.changesSettings && HotKeyAction.togglePower.changesSettings)
}
