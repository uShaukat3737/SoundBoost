import CoreAudio

/// A process Core Audio knows about (anything that has opened audio).
public struct AudioProcess: Equatable, Sendable {
    public let objectID: AudioObjectID
    public let pid: pid_t
    public let bundleID: String
    /// True while the process is sending audio to an output.
    public let isPlaying: Bool

    public init(objectID: AudioObjectID, pid: pid_t, bundleID: String, isPlaying: Bool) {
        self.objectID = objectID
        self.pid = pid
        self.bundleID = bundleID
        self.isPlaying = isPlaying
    }
}

public enum AudioProcesses {
    public static func all() -> [AudioProcess] {
        let ids: [AudioObjectID] = CoreAudioProperty.array(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
        return ids.compactMap { id in
            guard let pid: pid_t = CoreAudioProperty.value(id, kAudioProcessPropertyPID) else { return nil }
            let bundleID = CoreAudioProperty.string(id, kAudioProcessPropertyBundleID) ?? ""
            let running: UInt32 = CoreAudioProperty.value(id, kAudioProcessPropertyIsRunningOutput) ?? 0
            return AudioProcess(objectID: id, pid: pid, bundleID: bundleID, isPlaying: running != 0)
        }
    }
}

/// Attributes audio processes to apps: an exact bundle ID match, or a helper whose ID
/// extends the app's ("com.google.Chrome.helper" → "com.google.Chrome").
public enum AppGrouping {
    public static func group(_ processes: [AudioProcess], appIDs: [String]) -> [String: [AudioProcess]] {
        var groups: [String: [AudioProcess]] = [:]
        for process in processes where !process.bundleID.isEmpty {
            let owner = appIDs.filter { process.bundleID == $0 || process.bundleID.hasPrefix($0 + ".") }
                .max { $0.count < $1.count }
            if let owner { groups[owner, default: []].append(process) }
        }
        return groups
    }
}

/// One app whose audio gets its own tap and gain.
public struct AppTap: Equatable, Sendable {
    public let appID: String
    public let processes: [AudioObjectID]
    public let gain: Float
}

public enum AppTapPlan {
    /// Each tap is another stream on the aggregate device; keep the count modest.
    public static let maxApps = 16

    /// Apps with a non-default volume that currently have audio processes, sorted by bundle ID.
    public static func taps(volumes: [String: Float], groups: [String: [AudioProcess]]) -> [AppTap] {
        volumes.keys.sorted().compactMap { appID -> AppTap? in
            guard let gain = volumes[appID], gain != 1, let processes = groups[appID], !processes.isEmpty else { return nil }
            return AppTap(appID: appID, processes: processes.map(\.objectID), gain: gain)
        }
        .prefix(maxApps).map { $0 }
    }
}

/// Mixes tap streams (interleaved stereo, or mono) into planar L/R with a gain per tap.
/// Streams before `firstTap` belong to the output device's own inputs and are skipped.
public enum TapMix {
    public static func mix(from list: UnsafePointer<AudioBufferList>, firstTap: Int, gains: UnsafeBufferPointer<Float>,
                           left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        left.update(repeating: 0, count: frames)
        right.update(repeating: 0, count: frames)
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        for (tap, gain) in gains.enumerated() {
            let index = firstTap + tap
            guard index >= 0, index < buffers.count,
                  let src = buffers[index].mData?.assumingMemoryBound(to: Float.self) else { continue }
            let channels = max(1, Int(buffers[index].mNumberChannels))
            let rightChannel = channels >= 2 ? 1 : 0
            for i in 0..<min(frames, BufferIO.capacity(of: buffers[index])) {
                left[i] += src[i * channels] * gain
                right[i] += src[i * channels + rightChannel] * gain
            }
        }
    }
}
