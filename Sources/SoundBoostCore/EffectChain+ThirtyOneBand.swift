import AudioToolbox

extension Tuning {
    /// AUNBandEQ holds at most 16 bands, so the 31-band EQ is two chained units.
    static let eq31BandsPerUnit = 16
    static let eq31BandwidthOctaves: Float = 1.0 / 3.0
}

extension EffectChain {
    /// The unit and its local band index for one of the 31 bands.
    private func eq31Unit(for band: Int) -> (AudioUnitHost, AudioUnitParameterID) {
        band < Tuning.eq31BandsPerUnit
            ? (eq31Low, AudioUnitParameterID(band))
            : (eq31High, AudioUnitParameterID(band - Tuning.eq31BandsPerUnit))
    }

    func configureThirtyOneBand() {
        let last = AudioSettings.bandCount31 - 1
        for (band, frequency) in AudioSettings.bandFrequencies31.enumerated() {
            let (unit, i) = eq31Unit(for: band)
            let type = band == 0 ? kAUNBandEQFilterType_LowShelf
                : band == last ? kAUNBandEQFilterType_HighShelf : kAUNBandEQFilterType_Parametric
            unit.set(kAUNBandEQParam_FilterType + i, Float(type))
            unit.set(kAUNBandEQParam_Frequency + i, frequency)
            unit.set(kAUNBandEQParam_Bandwidth + i, Tuning.eq31BandwidthOctaves)
            unit.set(kAUNBandEQParam_BypassBand + i, 0)
        }
    }

    func applyThirtyOneBand(_ s: AudioSettings) {
        for (band, gain) in s.eqGains31.enumerated() {
            let (unit, i) = eq31Unit(for: band)
            unit.set(kAUNBandEQParam_Gain + i, gain)
        }
        let on = s.eqEnabled && s.eqMode == .thirtyOne
        if on && !state.eq31.load(ordering: .relaxed) {
            eq31Low.reset()
            eq31High.reset()
        }
        state.eq31.store(on, ordering: .relaxed)
    }
}
