import Carbon.HIToolbox
import os
import SoundBoostCore

/// Registers the global hotkeys with Carbon (no Accessibility permission needed).
@MainActor
final class HotKeyCenter {
    private static let log = Logger(subsystem: "local.soundboost", category: "hotkeys")
    private static let signature: OSType = 0x5342_4B59 // "SBKY"

    private let onAction: (HotKeyAction) -> Void
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    /// Shortcuts another app already owns.
    private(set) var conflicts: [HotKeyAction] = []

    init(onAction: @escaping (HotKeyAction) -> Void) {
        self.onAction = onAction
    }

    /// Re-registers every hotkey with the given shortcuts (or none when disabled).
    func update(enabled: Bool, shortcut: (HotKeyAction) -> HotKeyAction.Shortcut) {
        unregister()
        if enabled { register(shortcut) }
    }

    private func register(_ shortcutFor: (HotKeyAction) -> HotKeyAction.Shortcut) {
        installHandlerIfNeeded()
        conflicts = []
        for (index, action) in HotKeyAction.allCases.enumerated() {
            let shortcut = shortcutFor(action)
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id,
                                             GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                refs.append(ref)
            } else {
                conflicts.append(action)
                Self.log.error("Hotkey \(shortcut.display, privacy: .public) unavailable (\(status))")
            }
        }
    }

    private func unregister() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs = []
        conflicts = []
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &spec,
                                         Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status != noErr { Self.log.error("Could not install hotkey handler (\(status))") }
    }

    fileprivate func fire(_ id: UInt32) {
        let actions = HotKeyAction.allCases
        guard actions.indices.contains(Int(id)) else { return }
        onAction(actions[Int(id)])
    }
}

/// Carbon delivers hotkey events on the main thread.
private func hotKeyHandler(_: EventHandlerCallRef?, event: EventRef?, userData: UnsafeMutableRawPointer?) -> OSStatus {
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var hotKey = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                   nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
    guard status == noErr else { return status }
    let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
    MainActor.assumeIsolated { center.fire(hotKey.id) }
    return noErr
}
