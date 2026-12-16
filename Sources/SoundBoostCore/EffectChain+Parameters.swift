import AudioToolbox
import Synchronization

/// Tuning for the Apple audio units. Units follow each AU's parameter docs.
enum Tuning {
    static let eqBandwidthOctaves: Float = 1
    static let centsPerSemitone: Float = 100

    // Night Mode: amount 0...1 lowers the threshold and adds make-up gain.
    static let nightThresholdStart: Float = -10       // dB at amount 0
    static let nightThresholdDepth: Float = -30       // extra dB at amount 1
    static let nightHeadroomStart: Float = 6          // dB
    static let nightHeadroomDepth: Float = -5
    static let nightMakeupDepth: Float = 12           // dB at amount 1
    static let nightAttack: Float = 0.002             // s
    static let nightRelease: Float = 0.15             // s

    static let ambienceMaxMix: Float = 25             // % wet
    static let ambienceDecay: Float = 0.6             // s
    static let ambienceDecayNyquist: Float = 0.3
    static let ambienceMaxDelay: Float = 0.02         // s
    static let reverbMaxMix: Float = 50
    static let reverbDecay: Float = 2.5
    static let reverbDecayNyquist: Float = 1.2
    static let reverbMaxDelay: Float = 0.05

    static let delayMaxMix: Float = 40                // % wet
    static let delayTime: Float = 0.25                // s
    static let delayFeedback: Float = 30              // %
}

extension EffectChain {
    /// Read on the audio thread by `RenderContext`.
    var sleepWhenIdle: Bool { state.sleepWhenIdle.load(ordering: .relaxed) }

    /// The band count of an AUNBandEQ must be set before it is initialized.
    static func configureBands(_ unit: AudioUnit, count: Int) throws {
        var bands = UInt32(count)
        try AudioUnitHost.check(AudioUnitSetProperty(unit, kAUNBandEQProperty_NumberOfBands, kAudioUnitScope_Global, 0,
                                                     &bands, UInt32(MemoryLayout<UInt32>.size)), "EQ")
    }

    func configureStaticParameters() {
        let last = AudioSettings.bandCount - 1
        for (band, frequency) in AudioSettings.bandFrequencies.enumerated() {
            let i = AudioUnitParameterID(band)
            let type = band == 0 ? kAUNBandEQFilterType_LowShelf
                : band == last ? kAUNBandEQFilterType_HighShelf : kAUNBandEQFilterType_Parametric
            eq.set(kAUNBandEQParam_FilterType + i, Float(type))
            eq.set(kAUNBandEQParam_Frequency + i, frequency)
            eq.set(kAUNBandEQParam_Bandwidth + i, Tuning.eqBandwidthOctaves)
            eq.set(kAUNBandEQParam_BypassBand + i, 0)
        }
        configureCorrectionStages()
        configureThirtyOneBand()
        nightMode.set(kDynamicsProcessorParam_AttackTime, Tuning.nightAttack)
        nightMode.set(kDynamicsProcessorParam_ReleaseTime, Tuning.nightRelease)
        ambience.set(kReverb2Param_DecayTimeAt0Hz, Tuning.ambienceDecay)
        ambience.set(kReverb2Param_DecayTimeAtNyquist, Tuning.ambienceDecayNyquist)
        ambience.set(kReverb2Param_MaxDelayTime, Tuning.ambienceMaxDelay)
        reverb.set(kReverb2Param_DecayTimeAt0Hz, Tuning.reverbDecay)
        reverb.set(kReverb2Param_DecayTimeAtNyquist, Tuning.reverbDecayNyquist)
        reverb.set(kReverb2Param_MaxDelayTime, Tuning.reverbMaxDelay)
        delay.set(kDelayParam_DelayTime, Tuning.delayTime)
        delay.set(kDelayParam_Feedback, Tuning.delayFeedback)
    }

    /// Pushes new settings to the audio units and the audio thread. Call from one thread at a time.
    public func apply(_ settings: AudioSettings) {
        let s = settings.clamped()
        for (band, gain) in s.eqGains.enumerated() {
            eq.set(kAUNBandEQParam_Gain + AudioUnitParameterID(band), gain)
        }
        pitch.set(kNewTimePitchParam_Pitch, s.pitchSemitones * Tuning.centsPerSemitone)

        let night = s.nightMode.amount
        nightMode.set(kDynamicsProcessorParam_Threshold, Tuning.nightThresholdStart + night * Tuning.nightThresholdDepth)
        nightMode.set(kDynamicsProcessorParam_HeadRoom, Tuning.nightHeadroomStart + night * Tuning.nightHeadroomDepth)
        nightMode.set(kDynamicsProcessorParam_OverallGain, night * Tuning.nightMakeupDepth)
        ambience.set(kReverb2Param_DryWetMix, s.ambience.amount * Tuning.ambienceMaxMix)
        reverb.set(kReverb2Param_DryWetMix, s.reverb.amount * Tuning.reverbMaxMix)
        delay.set(kDelayParam_WetDryMix, s.delay.amount * Tuning.delayMaxMix)

        state.spatialAmount.store(s.spatial.amount)
        state.widthAmount.store(1 + s.width.amount)
        state.balance.store(s.balance)
        state.gain.store(StereoDSP.linearGain(db: s.boostDB))
        state.preamp.store(StereoDSP.linearGain(db: s.preampDB))

        applyCorrectionStages(s)
        applyThirtyOneBand(s)
        toggle(state.eq, on: s.eqEnabled && s.eqMode == .ten, host: eq)
        toggle(state.pitch, on: s.pitchEnabled && s.pitchSemitones != 0, host: pitch)
        toggle(state.nightMode, on: s.nightMode.enabled, host: nightMode)
        toggle(state.ambience, on: s.ambience.enabled, host: ambience)
        toggle(state.reverb, on: s.reverb.enabled, host: reverb)
        toggle(state.delay, on: s.delay.enabled, host: delay)
        state.spatial.store(s.spatial.enabled, ordering: .relaxed)
        state.width.store(s.width.enabled, ordering: .relaxed)
        state.enabled.store(s.enabled, ordering: .relaxed)
        state.sleepWhenIdle.store(s.sleepWhenIdle, ordering: .relaxed)
    }

    /// Resets a unit as it is switched on, so it never plays a stale tail from last time.
    func toggle(_ flag: borrowing Atomic<Bool>, on: Bool, host: AudioUnitHost) {
        let wasOn = flag.load(ordering: .relaxed)
        if on && !wasOn { host.reset() }
        flag.store(on, ordering: .relaxed)
    }
}
