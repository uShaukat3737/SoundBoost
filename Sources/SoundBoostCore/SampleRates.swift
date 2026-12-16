import CoreAudio

/// Reads and sets an output device's nominal sample rate.
public enum SampleRates {
    public enum Error: Swift.Error, Equatable {
        case unsupported
        case failed(OSStatus)
    }

    static let standard: [Double] = [44_100, 48_000, 88_200, 96_000, 176_400, 192_000]

    public static func available(for device: AudioObjectID) -> [Double] {
        discrete(from: CoreAudioProperty.array(device, kAudioDevicePropertyAvailableNominalSampleRates))
    }

    public static func current(of device: AudioObjectID) -> Double? {
        CoreAudioProperty.value(device, kAudioDevicePropertyNominalSampleRate)
    }

    /// Changes the hardware rate. Only rates the device reports are accepted.
    public static func set(_ rate: Double, on device: AudioObjectID) throws {
        guard available(for: device).contains(rate) else { throw Error.unsupported }
        var address = CoreAudioProperty.address(kAudioDevicePropertyNominalSampleRate)
        var value = rate
        let status = AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Double>.size), &value)
        guard status == noErr else { throw Error.failed(status) }
    }

    /// Fixed rates as-is; continuous ranges become the standard rates inside them. Sorted, unique.
    static func discrete(from ranges: [AudioValueRange]) -> [Double] {
        var rates = Set<Double>()
        for range in ranges {
            if range.mMinimum == range.mMaximum {
                rates.insert(range.mMinimum)
            } else {
                standard.filter { (range.mMinimum...range.mMaximum).contains($0) }.forEach { rates.insert($0) }
            }
        }
        return rates.sorted()
    }
}
