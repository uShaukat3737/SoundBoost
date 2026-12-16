import Testing
@testable import SoundBoostCore

@Test func idleAfterSustainedSilenceAndWakesOnSound() {
    var idle = IdleDetector(sampleRate: 100, idleSeconds: 1)
    let silence = [Float](repeating: 0, count: 60), hiss = [Float](repeating: 1e-7, count: 60)
    var sound = silence
    sound[30] = 0.1

    func feed(_ x: [Float]) -> Bool { var result = false; _ = process(x, x) { result = idle.update(left: $0, right: $1, frames: $2) }; return result }

    #expect(feed(silence) == false)
    #expect(feed(hiss) == true)
    #expect(feed(sound) == false)
    #expect(feed(silence) == false)
}
