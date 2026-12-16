import CoreAudio
import Dispatch
import os

/// Calls `onChange` on the main queue when the device list or the default output changes.
public final class DeviceObserver {
    private static let log = Logger(subsystem: "local.soundboost", category: "devices")
    private static let selectors = [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice]
    private let block: AudioObjectPropertyListenerBlock

    public init(onChange: @escaping @Sendable () -> Void) {
        block = { _, _ in onChange() }
        for selector in Self.selectors {
            var address = CoreAudioProperty.address(selector)
            let status = AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, block)
            if status != noErr { Self.log.error("Could not observe devices (\(status))") }
        }
    }

    deinit {
        for selector in Self.selectors {
            var address = CoreAudioProperty.address(selector)
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, block)
        }
    }
}
