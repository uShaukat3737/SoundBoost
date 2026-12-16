import AppKit
import SoundBoostCore
import SwiftUI

/// Click, then type a key combination; Esc cancels. Reset returns to the default.
struct HotKeyRecorder: View {
    static let escapeKeyCode: UInt16 = 53

    @Bindable var model: AppModel
    let action: HotKeyAction
    @State private var monitor: Any?

    private var isRecording: Bool { model.recordingHotkey == action }

    var body: some View {
        HStack(spacing: 4) {
            Button { isRecording ? stop() : start() } label: {
                (isRecording ? Text("Type shortcut…") : Text(verbatim: model.settings.shortcut(for: action).display))
                    .monospaced()
                    .foregroundStyle(model.hotKeyConflicts.contains(action) ? .red : .primary)
            }
            .controlSize(.small)
            .help("Click, then press the new key combination. Esc cancels.")
            if model.hotKeyConflicts.contains(action) {
                Label("Already used by another app", systemImage: "exclamationmark.triangle.fill")
                    .labelStyle(.iconOnly).foregroundStyle(.yellow)
                    .help("Already used by another app")
            }
            if model.settings.hotkeys[action.rawValue] != nil {
                Button { model.settings.hotkeys[action.rawValue] = nil } label: { Label("Reset to the default shortcut", systemImage: "arrow.uturn.backward").labelStyle(.iconOnly) }
                    .buttonStyle(.borderless).controlSize(.small)
                    .help("Reset to the default shortcut")
            }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        stop()
        model.recordingHotkey = action
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode != Self.escapeKeyCode {
                model.setShortcut(KeyLabels.shortcut(from: event), for: action)
            }
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if model.recordingHotkey == action { model.recordingHotkey = nil }
    }
}

/// Turns a key event into a Carbon shortcut with a readable label.
enum KeyLabels {
    /// Keys whose characters aren't printable (function keys, arrows, ...).
    static let special: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 123: "←", 124: "→", 125: "↓", 126: "↑",
        49: "Space", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
    ]

    static func shortcut(from event: NSEvent) -> HotKeyAction.Shortcut {
        let flags = event.modifierFlags
        var mods: UInt32 = 0
        if flags.contains(.command) { mods |= HotKeyAction.cmdKey }
        if flags.contains(.shift) { mods |= HotKeyAction.shiftKey }
        if flags.contains(.option) { mods |= HotKeyAction.optionKey }
        if flags.contains(.control) { mods |= HotKeyAction.controlKey }
        let label = special[event.keyCode] ?? (event.charactersIgnoringModifiers ?? "").uppercased()
        return HotKeyAction.Shortcut(keyCode: UInt32(event.keyCode), modifiers: mods, key: label)
    }
}
