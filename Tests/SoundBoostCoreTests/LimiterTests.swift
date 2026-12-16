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
