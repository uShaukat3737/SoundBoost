import CoreAudio

public struct OutputDevice: Identifiable, Equatable, Hashable, Sendable {
    public let id: AudioObjectID
    public let uid: String
    public let name: String
}

/// Reads the system's audio output devices from Core Audio.
public enum OutputDevices {
    public static func all() -> [OutputDevice] {
        let ids: [AudioObjectID] = CoreAudioProperty.array(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices)
        return ids.compactMap { id in
            guard outputChannelCount(id) > 0,
                  let uid = CoreAudioProperty.string(id, kAudioDevicePropertyDeviceUID),
                  let name = CoreAudioProperty.string(id, kAudioObjectPropertyName) else { return nil }
            return OutputDevice(id: id, uid: uid, name: name)
        }
    }

    public static func defaultOutputID() -> AudioObjectID? {
        let id: AudioObjectID? = CoreAudioProperty.value(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice)
        return id == kAudioObjectUnknown ? nil : id
    }

    public static func defaultOutputUID() -> String? {
        defaultOutputID().flatMap { CoreAudioProperty.string($0, kAudioDevicePropertyDeviceUID) }
    }

    public static func deviceID(forUID uid: String) -> AudioObjectID? {
        all().first { $0.uid == uid }?.id
    }

    static func outputChannelCount(_ id: AudioObjectID) -> Int {
        var address = CoreAudioProperty.address(kAudioDevicePropertyStreamConfiguration, scope: kAudioObjectPropertyScopeOutput)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, raw) == noErr else { return 0 }
        let list = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return list.reduce(0) { $0 + Int($1.mNumberChannels) }
    }
}

/// Thin typed wrappers over AudioObjectGetPropertyData.
enum CoreAudioProperty {
    static func address(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func value<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> T? {
        var address = address(selector)
        var size = UInt32(MemoryLayout<T>.size)
        let raw = UnsafeMutableRawPointer.allocate(byteCount: MemoryLayout<T>.size, alignment: MemoryLayout<T>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, raw) == noErr else { return nil }
        return raw.load(as: T.self)
    }

    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var size = UInt32(MemoryLayout<CFString?>.size)
        var result: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr,
              let string = result?.takeRetainedValue() else { return nil }
        return string as String
    }

    static func array<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [T] {
        var address = address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        return Array(unsafeUninitializedCapacity: Int(size) / MemoryLayout<T>.stride) { buffer, count in
            guard let base = buffer.baseAddress,
                  AudioObjectGetPropertyData(object, &address, 0, nil, &size, base) == noErr else { count = 0; return }
            count = Int(size) / MemoryLayout<T>.stride
        }
    }
}
