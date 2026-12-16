import CoreAudio

/// Whether SoundBoost should process audio for an output device.
public enum OutputCompatibility: Equatable, Sendable {
    case supported
    /// AirPlay can't join an aggregate device reliably; pause and let macOS play normally.
    case airPlay
    /// Virtual/loopback and aggregate devices may feed back into the tap or fail to aggregate.
    case unsupported

    public static func classify(transport: UInt32?) -> OutputCompatibility {
        switch transport {
        case kAudioDeviceTransportTypeAirPlay: return .airPlay
        case kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate,
             kAudioDeviceTransportTypeAutoAggregate: return .unsupported
        default: return .supported
        }
    }

    public static func transport(of device: AudioObjectID) -> UInt32? {
        CoreAudioProperty.value(device, kAudioDevicePropertyTransportType)
    }

    public static func check(uid: String) -> OutputCompatibility {
        classify(transport: OutputDevices.deviceID(forUID: uid).flatMap(transport(of:)))
    }
}
