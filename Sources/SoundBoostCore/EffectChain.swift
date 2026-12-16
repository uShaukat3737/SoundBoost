import AudioToolbox

/// The full processing chain:
/// Preamp → Headphone EQ → EQ → Clarity → Pitch → Night Mode → Multiband → Spatial → Width → Balance
/// → Phase invert → 3D Surround → Ambience → Reverb → Delay → Boost → Limiter.
/// `apply` is called from the UI thread; `process` from the real-time audio thread.
public final class EffectChain: @unchecked Sendable {
    public let sampleRate: Double
    public let maxFrames: Int

    let headphoneEQ: AudioUnitHost
    let eq: AudioUnitHost
    let eq31Low: AudioUnitHost
    let eq31High: AudioUnitHost
    let clarity: AudioUnitHost
    let multiband: AudioUnitHost
    let pitch: AudioUnitHost
    let nightMode: AudioUnitHost
    let ambience: AudioUnitHost
    let reverb: AudioUnitHost
    let delay: AudioUnitHost
    let spatial: SpatialProcessor
    let surround: SurroundProcessor
    let limiter: Limiter
    let state = ChainState()

    public init(sampleRate: Double, maxFrames: Int) throws {
        guard sampleRate.isFinite, sampleRate > 0, maxFrames > 0 else { throw EffectChainError.invalidFormat }
        self.sampleRate = sampleRate
        self.maxFrames = maxFrames

        func host(_ name: String, _ type: OSType, _ subType: OSType,
                  configure: (AudioUnit) throws -> Void = { _ in }) throws -> AudioUnitHost {
            try AudioUnitHost(name: name, type: type, subType: subType, sampleRate: sampleRate,
                              maxFrames: maxFrames, configure: configure)
        }
        headphoneEQ = try host("Headphone EQ", kAudioUnitType_Effect, kAudioUnitSubType_NBandEQ) {
            try Self.configureBands($0, count: HeadphoneProfile.maxFilters)
        }
        eq = try host("EQ", kAudioUnitType_Effect, kAudioUnitSubType_NBandEQ) {
            try Self.configureBands($0, count: AudioSettings.bandCount)
        }
        eq31Low = try host("EQ 31 low", kAudioUnitType_Effect, kAudioUnitSubType_NBandEQ) {
            try Self.configureBands($0, count: Tuning.eq31BandsPerUnit)
        }
        eq31High = try host("EQ 31 high", kAudioUnitType_Effect, kAudioUnitSubType_NBandEQ) {
            try Self.configureBands($0, count: AudioSettings.bandCount31 - Tuning.eq31BandsPerUnit)
        }
        clarity = try host("Clarity", kAudioUnitType_Effect, kAudioUnitSubType_NBandEQ) {
            try Self.configureBands($0, count: Tuning.clarityBands)
        }
        multiband = try host("Multiband", kAudioUnitType_Effect, kAudioUnitSubType_MultiBandCompressor)
        pitch = try host("Pitch", kAudioUnitType_FormatConverter, kAudioUnitSubType_NewTimePitch)
        nightMode = try host("Night Mode", kAudioUnitType_Effect, kAudioUnitSubType_DynamicsProcessor)
        ambience = try host("Ambience", kAudioUnitType_Effect, kAudioUnitSubType_Reverb2)
        reverb = try host("Reverb", kAudioUnitType_Effect, kAudioUnitSubType_Reverb2)
        delay = try host("Delay", kAudioUnitType_Effect, kAudioUnitSubType_Delay)
        spatial = SpatialProcessor(sampleRate: sampleRate)
        surround = try SurroundProcessor(sampleRate: sampleRate, maxFrames: maxFrames)
        limiter = Limiter(sampleRate: sampleRate)

        configureStaticParameters()
        apply(AudioSettings())
    }

    /// Processes any number of frames in place, in chunks of `maxFrames`.
    public func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        var offset = 0
        while offset < frames {
            let n = min(maxFrames, frames - offset)
            processChunk(left: left + offset, right: right + offset, frames: n)
            offset += n
        }
    }

    private func processChunk(left l: UnsafeMutablePointer<Float>, right r: UnsafeMutablePointer<Float>, frames n: Int) {
        guard state.enabled.load(ordering: .relaxed) else { return }
        let preamp = state.preamp.value
        if preamp != 1 { StereoDSP.applyGain(preamp, left: l, right: r, frames: n) }
        if state.headphoneEQ.load(ordering: .relaxed) { headphoneEQ.render(left: l, right: r, frames: n) }
        if state.eq.load(ordering: .relaxed) { eq.render(left: l, right: r, frames: n) }
        if state.eq31.load(ordering: .relaxed) {
            eq31Low.render(left: l, right: r, frames: n)
            eq31High.render(left: l, right: r, frames: n)
        }
        if state.clarity.load(ordering: .relaxed) { clarity.render(left: l, right: r, frames: n) }
        if state.pitch.load(ordering: .relaxed) { pitch.render(left: l, right: r, frames: n) }
        if state.nightMode.load(ordering: .relaxed) { nightMode.render(left: l, right: r, frames: n) }
        if state.multiband.load(ordering: .relaxed) { multiband.render(left: l, right: r, frames: n) }
        if state.spatial.load(ordering: .relaxed) {
            spatial.process(amount: state.spatialAmount.value, left: l, right: r, frames: n)
        }
        if state.width.load(ordering: .relaxed) {
            StereoDSP.applyWidth(state.widthAmount.value, left: l, right: r, frames: n)
        }
        let balance = state.balance.value
        if balance != 0 { StereoDSP.applyBalance(balance, left: l, right: r, frames: n) }
        if state.phaseInvert.load(ordering: .relaxed) { StereoDSP.invertRight(left: l, right: r, frames: n) }
        if state.surround.load(ordering: .relaxed) { surround.process(left: l, right: r, frames: n) }
        if state.ambience.load(ordering: .relaxed) { ambience.render(left: l, right: r, frames: n) }
        if state.reverb.load(ordering: .relaxed) { reverb.render(left: l, right: r, frames: n) }
        if state.delay.load(ordering: .relaxed) { delay.render(left: l, right: r, frames: n) }
        StereoDSP.applyGain(state.gain.value, left: l, right: r, frames: n)
        limiter.process(left: l, right: r, frames: n)
    }
}
