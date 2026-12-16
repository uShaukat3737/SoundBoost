import CoreAudio
import Testing
@testable import SoundBoostCore

@Test func sampleRatesExpandRangesAndRejectUnsupportedRates() throws {
    let ranges = [AudioValueRange(mMinimum: 44_100, mMaximum: 44_100),
                  AudioValueRange(mMinimum: 48_000, mMaximum: 96_000),
                  AudioValueRange(mMinimum: 48_000, mMaximum: 48_000)]
    #expect(SampleRates.discrete(from: ranges) == [44_100, 48_000, 88_200, 96_000])
    #expect(SampleRates.discrete(from: []) == [])

    let id = try #require(OutputDevices.defaultOutputID())
    let current = try #require(SampleRates.current(of: id))
    #expect(SampleRates.available(for: id).contains(current))
    #expect(throws: SampleRates.Error.unsupported) { try SampleRates.set(12_345, on: id) }
}
