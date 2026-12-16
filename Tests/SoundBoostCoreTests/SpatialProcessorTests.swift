import Testing
@testable import SoundBoostCore

@Test func spatialLeavesMonoAndZeroAmountUntouched() {
    let spatial = SpatialProcessor(sampleRate: 48_000)
    let mono: [Float] = (0..<1_000).map { Float($0 % 7) / 7 }
    let (ml, mr) = process(mono, mono) { spatial.process(amount: 1, left: $0, right: $1, frames: $2) }
    #expect(ml == mono && mr == mono)

    let fresh = SpatialProcessor(sampleRate: 48_000)
    let l: [Float] = [1, 0, 0, 0], r: [Float] = [0, 0, 0, 0]
    let (zl, zr) = process(l, r) { fresh.process(amount: 0, left: $0, right: $1, frames: $2) }
    #expect(zl == l && zr == r)
}

@Test func spatialEchoesSideSignalAfterDelay() {
    let spatial = SpatialProcessor(sampleRate: 1_000, delayMs: 3)
    let (l, r) = process([1, 0, 0, 0, 0], [0, 0, 0, 0, 0]) { spatial.process(amount: 1, left: $0, right: $1, frames: $2) }
    #expect(l == [1, 0, 0, 0.5, 0])
    #expect(r == [0, 0, 0, -0.5, 0])
}
