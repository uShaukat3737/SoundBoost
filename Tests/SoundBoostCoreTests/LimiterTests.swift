import Testing
@testable import SoundBoostCore

@Test func limiterNeverExceedsCeilingAndLeavesQuietAudioAlone() {
    let limiter = Limiter(sampleRate: rate)
    let loud = sine(440, amplitude: 5, frames: 48_000)
    let (ll, lr) = process(loud, loud) { limiter.process(left: $0, right: $1, frames: $2) }
    #expect(peak(ll[...]) <= Limiter.ceiling && peak(lr[...]) <= Limiter.ceiling)
    #expect(peak(ll[24_000...]) > Limiter.ceiling * 0.95)

    let fresh = Limiter(sampleRate: rate)
    let quiet = sine(440, amplitude: 0.5, frames: 4_800)
    let (ql, _) = process(quiet, quiet) { fresh.process(left: $0, right: $1, frames: $2) }
    #expect(ql == quiet)

    let spiky = Limiter(sampleRate: rate)
    let (nl, _) = process([.infinity, .nan, 0.5], [0, 0, 0]) { spiky.process(left: $0, right: $1, frames: $2) }
    #expect(nl.allSatisfy { $0.isFinite && abs($0) <= Limiter.ceiling })
}

/// A spike, then quiet sound for `seconds`: returns the quiet part's peak after limiting.
private func quietPeakAfterSpike(seconds: Double, quiet: Float = 0.1, spike: Float = 2) -> Float {
    let limiter = Limiter(sampleRate: rate)
    let spikeFrames = 480, quietFrames = Int(seconds * rate)
    let signal = sine(440, amplitude: spike, frames: spikeFrames) + sine(440, amplitude: quiet, frames: quietFrames)
    let (left, _) = process(signal, signal) { limiter.process(left: $0, right: $1, frames: $2) }
    return peak(left[(spikeFrames + quietFrames - 4_800)...])   // the last 0.1 s
}

@Test func limiterHoldsTheCorrectionForThreeSecondsAfterASpike() {
    let corrected = 0.1 * Limiter.ceiling / 2
    #expect(abs(quietPeakAfterSpike(seconds: 2.5) - corrected) < 0.01)
}

@Test func limiterReturnsToTheBoostedLevelAfterTheHold() {
    let afterHoldAndRelease = Limiter.holdSeconds + Limiter.releaseSeconds * 8
    #expect(abs(quietPeakAfterSpike(seconds: afterHoldAndRelease) - 0.1) < 0.002)
}

@Test func aSecondSpikeDuringTheHoldRestartsIt() {
    let limiter = Limiter(sampleRate: rate)
    let second = Int(rate)
    let signal = sine(440, amplitude: 2, frames: 480) + sine(440, amplitude: 0.1, frames: 2 * second)
        + sine(440, amplitude: 2, frames: 480) + sine(440, amplitude: 0.1, frames: 2 * second)
    let (left, _) = process(signal, signal) { limiter.process(left: $0, right: $1, frames: $2) }
    // 4 s after the first spike but 2 s after the second: still corrected.
    #expect(abs(peak(left[(left.count - 4_800)...]) - 0.1 * Limiter.ceiling / 2) < 0.01)
}

@Test func aLongExplosionKeepsTheSoundDownUntilThreeSecondsAfterItEnds() {
    let limiter = Limiter(sampleRate: rate)
    let second = Int(rate)
    let bang = sine(440, amplitude: 2, frames: 480)
    let rumble = sine(440, amplitude: 1.2, frames: 4 * second)        // quieter, but still over the limit
    let dialogue = sine(440, amplitude: 0.1, frames: second * 5 / 2)
    let signal = bang + rumble + dialogue
    let (left, _) = process(signal, signal) { limiter.process(left: $0, right: $1, frames: $2) }
    // 2.5 s after the explosion: still at the bang's correction.
    #expect(abs(peak(left[(left.count - 4_800)...]) - 0.1 * Limiter.ceiling / 2) < 0.01)
}
