import AudioToolbox
import os
import Synchronization

public enum EffectChainError: Error, Equatable {
    case invalidFormat
    case audioUnitMissing(String)
    case audioUnitFailed(String, OSStatus)
}

/// Hosts one Apple audio unit and renders stereo Float32 through it in place.
/// `render` is allocation-free and meant for the real-time thread.
final class AudioUnitHost: @unchecked Sendable {
    private static let log = Logger(subsystem: "local.soundboost", category: "audiounit")
    static let channels = 2

    let name: String
    private let unit: AudioUnit
    private let maxFrames: Int
    private let output: UnsafeMutableAudioBufferListPointer
    private let outLeft: UnsafeMutablePointer<Float>
    private let outRight: UnsafeMutablePointer<Float>
    private var source: (left: UnsafePointer<Float>, right: UnsafePointer<Float>, frames: Int)?
    private var timeStamp = AudioTimeStamp()
    private let reportedFailure = Atomic<Bool>(false)

    init(name: String, type: OSType, subType: OSType, sampleRate: Double, maxFrames: Int,
         configure: (AudioUnit) throws -> Void = { _ in }) throws {
        var desc = AudioComponentDescription(componentType: type, componentSubType: subType,
                                             componentManufacturer: kAudioUnitManufacturer_Apple,
                                             componentFlags: 0, componentFlagsMask: 0)
        guard let component = AudioComponentFindNext(nil, &desc) else { throw EffectChainError.audioUnitMissing(name) }
        var instance: AudioUnit?
        try Self.check(AudioComponentInstanceNew(component, &instance), name)
        guard let instance else { throw EffectChainError.audioUnitMissing(name) }

        self.name = name
        self.unit = instance
        self.maxFrames = maxFrames
        outLeft = .allocate(capacity: maxFrames)
        outRight = .allocate(capacity: maxFrames)
        output = AudioBufferList.allocate(maximumBuffers: Self.channels)
        timeStamp.mFlags = .sampleTimeValid

        try setUp(sampleRate: sampleRate)
        try configure(instance)
        try Self.check(AudioUnitInitialize(instance), name)
    }

    deinit {
        AudioUnitUninitialize(unit)
        AudioComponentInstanceDispose(unit)
        outLeft.deallocate()
        outRight.deallocate()
        free(output.unsafeMutablePointer)
    }

    func set(_ parameter: AudioUnitParameterID, _ value: Float) {
        let status = AudioUnitSetParameter(unit, parameter, kAudioUnitScope_Global, 0, value, 0)
        if status != noErr {
            Self.log.error("\(self.name, privacy: .public): parameter \(parameter) failed (\(status))")
        }
    }

    /// Clears tails and delay lines. Call only while the unit is not being rendered.
    func reset() {
        AudioUnitReset(unit, kAudioUnitScope_Global, 0)
    }

    /// Processes `frames` (≤ maxFrames) in place. On failure the audio passes through unchanged.
    func render(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        source = (UnsafePointer(left), UnsafePointer(right), frames)
        defer { source = nil }
        let bytes = UInt32(frames * MemoryLayout<Float>.size)
        output[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: bytes, mData: outLeft)
        output[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: bytes, mData: outRight)

        var flags = AudioUnitRenderActionFlags()
        let status = AudioUnitRender(unit, &flags, &timeStamp, 0, UInt32(frames), output.unsafeMutablePointer)
        timeStamp.mSampleTime += Double(frames)
        guard status == noErr else { return reportFailure(status) }

        // An AU may point mData at its own memory, so copy from whatever it returned.
        BufferIO.readStereo(from: output.unsafePointer, left: left, right: right, frames: frames)
    }

    fileprivate func provideInput(frames: Int, into list: UnsafeMutablePointer<AudioBufferList>) {
        guard let source else {
            for buffer in UnsafeMutableAudioBufferListPointer(list) {
                buffer.mData?.initializeMemory(as: UInt8.self, repeating: 0, count: Int(buffer.mDataByteSize))
            }
            return
        }
        BufferIO.writeStereo(left: source.left, right: source.right, frames: min(frames, source.frames), to: list)
    }

    /// Logs the first render failure only, to keep the audio thread quiet.
    private func reportFailure(_ status: OSStatus) {
        guard !reportedFailure.exchange(true, ordering: .relaxed) else { return }
        Self.log.error("\(self.name, privacy: .public): render failed (\(status)), passing audio through")
    }

    private func setUp(sampleRate: Double) throws {
        var format = Self.format(sampleRate: sampleRate)
        let formatSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        for scope in [kAudioUnitScope_Input, kAudioUnitScope_Output] {
            try Self.check(AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, scope, 0, &format, formatSize), name)
        }
        var frames = UInt32(maxFrames)
        try Self.check(AudioUnitSetProperty(unit, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0,
                                            &frames, UInt32(MemoryLayout<UInt32>.size)), name)
        var callback = AURenderCallbackStruct(inputProc: hostInputCallback,
                                              inputProcRefCon: Unmanaged.passUnretained(self).toOpaque())
        try Self.check(AudioUnitSetProperty(unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0,
                                            &callback, UInt32(MemoryLayout<AURenderCallbackStruct>.size)), name)
    }

    static func format(sampleRate: Double) -> AudioStreamBasicDescription {
        let bytes = UInt32(MemoryLayout<Float>.size)
        return AudioStreamBasicDescription(
            mSampleRate: sampleRate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved,
            mBytesPerPacket: bytes, mFramesPerPacket: 1, mBytesPerFrame: bytes,
            mChannelsPerFrame: UInt32(channels), mBitsPerChannel: bytes * 8, mReserved: 0)
    }

    static func check(_ status: OSStatus, _ name: String) throws {
        guard status == noErr else { throw EffectChainError.audioUnitFailed(name, status) }
    }
}

private func hostInputCallback(refCon: UnsafeMutableRawPointer, flags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
                               timeStamp: UnsafePointer<AudioTimeStamp>, bus: UInt32, frames: UInt32,
                               data: UnsafeMutablePointer<AudioBufferList>?) -> OSStatus {
    guard let data else { return noErr }
    Unmanaged<AudioUnitHost>.fromOpaque(refCon).takeUnretainedValue().provideInput(frames: Int(frames), into: data)
    return noErr
}
