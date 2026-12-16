import AudioToolbox
import Foundation

extension Tuning {
    static let clarityBands = 2
    static let clarityPresenceHz: Float = 3_000
    static let clarityPresenceOctaves: Float = 1.5
    static let clarityPresenceMaxDB: Float = 3
    static let clarityShelfHz: Float = 6_000
    static let clarityShelfMaxDB: Float = 6

    static let multibandCrossovers: [Float] = [200, 1_500, 6_000]        // Hz
    static let multibandThresholdStart: Float = -10                      // dB
    static let multibandThresholdDepth: Float = -30
    static let multibandHeadroomStart: Float = 6
    static let multibandHeadroomDepth: Float = -5
    static let multibandMakeupDepth: Float = 12
    static let multibandAttack: Float = 0.005                            // s
    static let multibandRelease: Float = 0.15                            // s

    static let bandwidthRange: ClosedRange<Float> = 0.05...5             // AUNBandEQ octaves
}

extension EffectChain {
    func configureCorrectionStages() {
        clarity.set(kAUNBandEQParam_FilterType, Float(kAUNBandEQFilterType_Parametric))
        clarity.set(kAUNBandEQParam_Frequency, Tuning.clarityPresenceHz)
        clarity.set(kAUNBandEQParam_Bandwidth, Tuning.clarityPresenceOctaves)
        clarity.set(kAUNBandEQParam_FilterType + 1, Float(kAUNBandEQFilterType_HighShelf))
        clarity.set(kAUNBandEQParam_Frequency + 1, Tuning.clarityShelfHz)
        for band in 0..<AudioUnitParameterID(Tuning.clarityBands) { clarity.set(kAUNBandEQParam_BypassBand + band, 0) }

        let crossovers = [kMultibandCompressorParam_Crossover1, kMultibandCompressorParam_Crossover2, kMultibandCompressorParam_Crossover3]
        for (parameter, hz) in zip(crossovers, Tuning.multibandCrossovers) { multiband.set(parameter, hz) }
        multiband.set(kMultibandCompressorParam_AttackTime, Tuning.multibandAttack)
        multiband.set(kMultibandCompressorParam_ReleaseTime, Tuning.multibandRelease)
    }

    func applyCorrectionStages(_ s: AudioSettings) {
        clarity.set(kAUNBandEQParam_Gain, s.clarity.amount * Tuning.clarityPresenceMaxDB)
        clarity.set(kAUNBandEQParam_Gain + 1, s.clarity.amount * Tuning.clarityShelfMaxDB)

        let a = s.multiband.amount
        let thresholds = [kMultibandCompressorParam_Threshold1, kMultibandCompressorParam_Threshold2,
                          kMultibandCompressorParam_Threshold3, kMultibandCompressorParam_Threshold4]
        let headrooms = [kMultibandCompressorParam_Headroom1, kMultibandCompressorParam_Headroom2,
                         kMultibandCompressorParam_Headroom3, kMultibandCompressorParam_Headroom4]
        for parameter in thresholds { multiband.set(parameter, Tuning.multibandThresholdStart + a * Tuning.multibandThresholdDepth) }
        for parameter in headrooms { multiband.set(parameter, Tuning.multibandHeadroomStart + a * Tuning.multibandHeadroomDepth) }
        multiband.set(kMultibandCompressorParam_Postgain, a * Tuning.multibandMakeupDepth)

        if let profile = s.headphoneProfile { applyHeadphoneProfile(profile) }
        toggle(state.headphoneEQ, on: s.headphoneEQEnabled && s.headphoneProfile != nil, host: headphoneEQ)
        toggle(state.clarity, on: s.clarity.enabled, host: clarity)
        toggle(state.multiband, on: s.multiband.enabled, host: multiband)
        state.phaseInvert.store(s.phaseInvert, ordering: .relaxed)
        surround.apply(s.surround)
        if s.surround.enabled && !state.surround.load(ordering: .relaxed) { surround.reset() }
        state.surround.store(s.surround.enabled, ordering: .relaxed)
    }

    private func applyHeadphoneProfile(_ profile: HeadphoneProfile) {
        headphoneEQ.set(kAUNBandEQParam_GlobalGain, profile.preamp)
        for band in 0..<HeadphoneProfile.maxFilters {
            let i = AudioUnitParameterID(band)
            guard band < profile.filters.count else {
                headphoneEQ.set(kAUNBandEQParam_BypassBand + i, 1)
                continue
            }
            let filter = profile.filters[band]
            headphoneEQ.set(kAUNBandEQParam_FilterType + i, Float(Self.filterType(filter.kind)))
            headphoneEQ.set(kAUNBandEQParam_Frequency + i, filter.frequency)
            headphoneEQ.set(kAUNBandEQParam_Gain + i, filter.gain)
            headphoneEQ.set(kAUNBandEQParam_Bandwidth + i, Self.octaves(q: filter.q))
            headphoneEQ.set(kAUNBandEQParam_BypassBand + i, 0)
        }
    }

    static func filterType(_ kind: ParametricFilter.Kind) -> Int {
        switch kind {
        case .peak: return kAUNBandEQFilterType_Parametric
        case .lowShelf: return kAUNBandEQFilterType_LowShelf
        case .highShelf: return kAUNBandEQFilterType_HighShelf
        }
    }

    /// Converts a filter Q to bandwidth in octaves: BW = 2/ln2 · asinh(1 / 2Q).
    static func octaves(q: Float) -> Float {
        clamp(2 / Float(M_LN2) * asinhf(1 / (2 * q)), to: Tuning.bandwidthRange)
    }
}
