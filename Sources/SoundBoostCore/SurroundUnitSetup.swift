import AudioToolbox
import os

/// One-time AUSpatialMixer configuration: five mono point-source inputs at their azimuths, stereo out.
struct SurroundUnitSetup {
    private static let log = Logger(subsystem: "local.soundboost", category: "surround")

    let unit: AudioUnit
    let sampleRate: Double
    let maxFrames: Int

    func configure(callback: @escaping AURenderCallback, refCon: UnsafeMutableRawPointer) throws {
        var count = UInt32(VirtualSpeaker.allCases.count)
        try set(kAudioUnitProperty_ElementCount, kAudioUnitScope_Input, 0, &count)
        var mono = format(channels: 1)
        var stereo = format(channels: UInt32(AudioUnitHost.channels))
        for speaker in VirtualSpeaker.allCases {
            let bus = AudioUnitElement(speaker.rawValue)
            try set(kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, bus, &mono)
            var algorithm = AUSpatializationAlgorithm.spatializationAlgorithm_UseOutputType.rawValue
            try set(kAudioUnitProperty_SpatializationAlgorithm, kAudioUnitScope_Input, bus, &algorithm)
            var mode = AUSpatialMixerSourceMode.spatialMixerSourceMode_PointSource.rawValue
            try set(kAudioUnitProperty_SpatialMixerSourceMode, kAudioUnitScope_Input, bus, &mode)
            var render = AURenderCallbackStruct(inputProc: callback, inputProcRefCon: refCon)
            try set(kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, bus, &render)
        }
        try set(kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &stereo)
        var noReverb: UInt32 = 0
        try set(kAudioUnitProperty_UsesInternalReverb, kAudioUnitScope_Global, 0, &noReverb)
        var frames = UInt32(maxFrames)
        try set(kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0, &frames)
        setOutputType(.headphones)
        try AudioUnitHost.check(AudioUnitInitialize(unit), "3D Surround")

        for speaker in VirtualSpeaker.allCases {
            let bus = AudioUnitElement(speaker.rawValue)
            AudioUnitSetParameter(unit, kSpatialMixerParam_Azimuth, kAudioUnitScope_Input, bus, speaker.azimuth, 0)
            AudioUnitSetParameter(unit, kSpatialMixerParam_Distance, kAudioUnitScope_Input, bus, SurroundProcessor.distanceMeters, 0)
        }
    }

    func setOutputType(_ type: SpeakerType) {
        var value: UInt32
        switch type {
        case .headphones: value = AUSpatialMixerOutputType.spatialMixerOutputType_Headphones.rawValue
        case .builtInSpeakers: value = AUSpatialMixerOutputType.spatialMixerOutputType_BuiltInSpeakers.rawValue
        case .externalSpeakers: value = AUSpatialMixerOutputType.spatialMixerOutputType_ExternalSpeakers.rawValue
        }
        let status = AudioUnitSetProperty(unit, kAudioUnitProperty_SpatialMixerOutputType, kAudioUnitScope_Global, 0,
                                          &value, UInt32(MemoryLayout<UInt32>.size))
        if status != noErr { Self.log.error("Speaker type not accepted (\(status))") }
    }

    /// The mixer's processing delay, so the dry signal can be delayed to match before blending.
    func latencyFrames() -> Int {
        var seconds: Float64 = 0
        var size = UInt32(MemoryLayout<Float64>.size)
        guard AudioUnitGetProperty(unit, kAudioUnitProperty_Latency, kAudioUnitScope_Global, 0, &seconds, &size) == noErr else { return 0 }
        return Int((seconds * sampleRate).rounded())
    }

    private func set<T>(_ property: AudioUnitPropertyID, _ scope: AudioUnitScope, _ element: AudioUnitElement, _ value: inout T) throws {
        try AudioUnitHost.check(AudioUnitSetProperty(unit, property, scope, element, &value, UInt32(MemoryLayout<T>.size)), "3D Surround")
    }

    private func format(channels: UInt32) -> AudioStreamBasicDescription {
        var f = AudioUnitHost.format(sampleRate: sampleRate)
        f.mChannelsPerFrame = channels
        return f
    }
}

/// Fixed delay for the dry L/R signal; allocation-free after init.
final class DryDelay: @unchecked Sendable {
    private let frames: Int
    private let left: UnsafeMutablePointer<Float>
    private let right: UnsafeMutablePointer<Float>
    private var index = 0

    init(frames: Int) {
        self.frames = max(0, frames)
        left = .allocate(capacity: max(1, frames))
        right = .allocate(capacity: max(1, frames))
        clear()
    }

    deinit {
        left.deallocate()
        right.deallocate()
    }

    func clear() {
        left.initialize(repeating: 0, count: max(1, frames))
        right.initialize(repeating: 0, count: max(1, frames))
    }

    /// Stores the new sample pair and returns the one from `frames` ago.
    func push(_ l: Float, _ r: Float) -> (Float, Float) {
        guard frames > 0 else { return (l, r) }
        let out = (left[index], right[index])
        left[index] = l
        right[index] = r
        index = index + 1 == frames ? 0 : index + 1
        return out
    }
}
