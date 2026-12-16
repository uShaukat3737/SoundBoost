import AudioToolbox
import os
import Synchronization

/// 3D Surround: upmixes stereo to five virtual speakers and renders them binaurally (or for speakers)
/// with Apple's AUSpatialMixer, then blends with the dry signal by `intensity`.
/// `process` is allocation-free and real-time safe; `apply` runs on the UI thread.
public final class SurroundProcessor: @unchecked Sendable {
    private static let log = Logger(subsystem: "local.soundboost", category: "surround")
    static let distanceMeters: Float = 1.5      // 0 m would render "in head", i.e. not spatialised
    static let makeupGain: Float = 1
    static let bassShelfHz: Float = 120
    static let bassMaxDB: Float = 9

    private let unit: AudioUnit
    private let maxFrames: Int
    private let buses: [UnsafeMutablePointer<Float>]
    private let wet: UnsafeMutableAudioBufferListPointer
    private let wetLeft: UnsafeMutablePointer<Float>
    private let wetRight: UnsafeMutablePointer<Float>
    private var dryDelay = DryDelay(frames: 0)
    private let bass: AudioUnitHost
    private var timeStamp = AudioTimeStamp()
    private let intensity = AtomicFloat(0)
    private let bassOn = Atomic<Bool>(false)
    private let reportedFailure = Atomic<Bool>(false)
    private var speakerType: SpeakerType?

    public init(sampleRate: Double, maxFrames: Int) throws {
        var desc = AudioComponentDescription(componentType: kAudioUnitType_Mixer, componentSubType: kAudioUnitSubType_SpatialMixer,
                                             componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0)
        guard let component = AudioComponentFindNext(nil, &desc) else { throw EffectChainError.audioUnitMissing("3D Surround") }
        var instance: AudioUnit?
        try AudioUnitHost.check(AudioComponentInstanceNew(component, &instance), "3D Surround")
        guard let instance else { throw EffectChainError.audioUnitMissing("3D Surround") }
        unit = instance
        self.maxFrames = maxFrames
        buses = VirtualSpeaker.allCases.map { _ in UnsafeMutablePointer<Float>.allocate(capacity: maxFrames) }
        wetLeft = .allocate(capacity: maxFrames)
        wetRight = .allocate(capacity: maxFrames)
        wet = AudioBufferList.allocate(maximumBuffers: AudioUnitHost.channels)
        timeStamp.mFlags = .sampleTimeValid
        bass = try AudioUnitHost(name: "Surround bass", type: kAudioUnitType_Effect, subType: kAudioUnitSubType_NBandEQ,
                                 sampleRate: sampleRate, maxFrames: maxFrames) { try EffectChain.configureBands($0, count: 1) }
        let configurator = SurroundUnitSetup(unit: unit, sampleRate: sampleRate, maxFrames: maxFrames)
        try configurator.configure(callback: surroundInputCallback, refCon: Unmanaged.passUnretained(self).toOpaque())
        dryDelay = DryDelay(frames: configurator.latencyFrames())
        bass.set(kAUNBandEQParam_FilterType, Float(kAUNBandEQFilterType_LowShelf))
        bass.set(kAUNBandEQParam_Frequency, Self.bassShelfHz)
        bass.set(kAUNBandEQParam_BypassBand, 0)
        apply(SurroundSettings())
    }

    deinit {
        AudioUnitUninitialize(unit)
        AudioComponentInstanceDispose(unit)
        buses.forEach { $0.deallocate() }
        wetLeft.deallocate()
        wetRight.deallocate()
        free(wet.unsafeMutablePointer)
    }

    public func apply(_ settings: SurroundSettings) {
        let s = settings.clamped()
        if s.speakerType != speakerType {
            speakerType = s.speakerType
            SurroundUnitSetup(unit: unit, sampleRate: 0, maxFrames: maxFrames).setOutputType(s.speakerType)
        }
        for speaker in VirtualSpeaker.allCases {
            AudioUnitSetParameter(unit, kSpatialMixerParam_Gain, kAudioUnitScope_Input, AudioUnitElement(speaker.rawValue),
                                  s.speakerGains[speaker.rawValue], 0)
        }
        intensity.store(s.intensity)
        bass.set(kAUNBandEQParam_Gain, s.bass * Self.bassMaxDB)
        bassOn.store(s.bass > 0, ordering: .relaxed)
    }

    /// Clears the delay lines and reverb state. Call only while not rendering.
    public func reset() {
        AudioUnitReset(unit, kAudioUnitScope_Global, 0)
        bass.reset()
        dryDelay.clear()
    }

    /// Processes up to `maxFrames` in place.
    public func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for speaker in VirtualSpeaker.allCases {
            Upmix.render(speaker, left: left, right: right, into: buses[speaker.rawValue], frames: frames)
        }
        let bytes = UInt32(frames * MemoryLayout<Float>.size)
        wet[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: bytes, mData: wetLeft)
        wet[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: bytes, mData: wetRight)
        var flags = AudioUnitRenderActionFlags()
        let status = AudioUnitRender(unit, &flags, &timeStamp, 0, UInt32(frames), wet.unsafeMutablePointer)
        timeStamp.mSampleTime += Double(frames)
        guard status == noErr, let wl = wet[0].mData?.assumingMemoryBound(to: Float.self),
              let wr = wet[1].mData?.assumingMemoryBound(to: Float.self) else { return reportFailure(status) }

        let mix = intensity.value, dry = 1 - mix, wetGain = mix * Self.makeupGain
        for i in 0..<frames {
            let (dl, dr) = dryDelay.push(left[i], right[i])
            left[i] = dl * dry + wl[i] * wetGain
            right[i] = dr * dry + wr[i] * wetGain
        }
        if bassOn.load(ordering: .relaxed) { bass.render(left: left, right: right, frames: frames) }
    }

    fileprivate func provide(bus: Int, frames: Int, into list: UnsafeMutablePointer<AudioBufferList>) {
        for buffer in UnsafeMutableAudioBufferListPointer(list) {
            guard let dst = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let n = min(frames, BufferIO.capacity(of: buffer), maxFrames)
            if buses.indices.contains(bus) { dst.update(from: buses[bus], count: n) } else { dst.update(repeating: 0, count: n) }
        }
    }

    private func reportFailure(_ status: OSStatus) {
        guard !reportedFailure.exchange(true, ordering: .relaxed) else { return }
        Self.log.error("3D Surround render failed (\(status)), passing audio through")
    }
}

private func surroundInputCallback(refCon: UnsafeMutableRawPointer, flags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
                                   timeStamp: UnsafePointer<AudioTimeStamp>, bus: UInt32, frames: UInt32,
                                   data: UnsafeMutablePointer<AudioBufferList>?) -> OSStatus {
    guard let data else { return noErr }
    Unmanaged<SurroundProcessor>.fromOpaque(refCon).takeUnretainedValue().provide(bus: Int(bus), frames: Int(frames), into: data)
    return noErr
}
