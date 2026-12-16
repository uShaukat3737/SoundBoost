import Foundation
import Testing
@testable import SoundBoostCore

@Test func surroundSettingsClampAndDefaultWhenMissing() throws {
    var s = AudioSettings()
    #expect(s.surround == SurroundSettings())
    s.surround.intensity = 3
    s.surround.bass = .nan
    s.surround.speakerGains = [99, -99]
    let c = s.clamped().surround
    #expect(c.intensity == 1 && c.bass == 0)
    #expect(c.speakerGains.count == VirtualSpeaker.allCases.count)
    #expect(c.speakerGains[0] == SurroundSettings.speakerGainRange.upperBound)
    #expect(c.speakerGains[1] == SurroundSettings.speakerGainRange.lowerBound)
    let old = try JSONDecoder().decode(AudioSettings.self, from: Data(#"{"boostDB": 3}"#.utf8))
    #expect(old.surround == SurroundSettings())
}

@Test func upmixSendsMonoToFrontsAndCentreAndSideToSurrounds() {
    let n = 4
    var buses = (0..<VirtualSpeaker.allCases.count).map { _ in [Float](repeating: 9, count: n) }
    let mono: [Float] = [0.5, 0.5, 0.5, 0.5]
    func upmix(_ l: [Float], _ r: [Float]) {
        l.withUnsafeBufferPointer { lp in r.withUnsafeBufferPointer { rp in
            for bus in buses.indices {
                buses[bus].withUnsafeMutableBufferPointer { out in
                    Upmix.render(VirtualSpeaker(rawValue: bus)!, left: lp.baseAddress!, right: rp.baseAddress!, into: out.baseAddress!, frames: n)
                }
            }
        } }
    }
    upmix(mono, mono)
    #expect(buses[VirtualSpeaker.frontLeft.rawValue] == mono)
    #expect(buses[VirtualSpeaker.center.rawValue].allSatisfy { $0 > 0 })
    #expect(buses[VirtualSpeaker.surroundLeft.rawValue].allSatisfy { $0 == 0 })
    #expect(buses[VirtualSpeaker.surroundRight.rawValue].allSatisfy { $0 == 0 })

    upmix([0.5, 0.5, 0.5, 0.5], [0, 0, 0, 0])
    #expect(buses[VirtualSpeaker.surroundLeft.rawValue].allSatisfy { $0 > 0 })
    #expect(buses[VirtualSpeaker.surroundRight.rawValue].allSatisfy { $0 < 0 })
}

func surroundOutput(_ settings: SurroundSettings, left: [Float], right: [Float]) throws -> ([Float], [Float]) {
    let surround = try SurroundProcessor(sampleRate: rate, maxFrames: 512)
    surround.apply(settings)
    var l = left, r = right
    var offset = 0
    while offset < l.count {
        let n = min(512, l.count - offset)
        l.withUnsafeMutableBufferPointer { lp in r.withUnsafeMutableBufferPointer { rp in
            surround.process(left: lp.baseAddress! + offset, right: rp.baseAddress! + offset, frames: n)
        } }
        offset += n
    }
    return (l, r)
}

func noise(_ frames: Int, amplitude: Float = 0.2) -> [Float] {
    var g = SystemRandomNumberGenerator()
    return (0..<frames).map { _ in Float.random(in: -amplitude...amplitude, using: &g) }
}

@Test func surroundLocalisesHardLeftAndKeepsCentredLevel() throws {
    var s = SurroundSettings(enabled: true)
    s.intensity = 1
    s.bass = 0
    let left = noise(48_000), silent = [Float](repeating: 0, count: 48_000)
    let (ll, lr) = try surroundOutput(s, left: left, right: silent)
    #expect(rms(ll[24_000...]) > rms(lr[24_000...]) * 1.5)
    #expect(rms(lr[24_000...]) > 0.001)

    let centre = noise(48_000)
    let (cl, cr) = try surroundOutput(s, left: centre, right: centre)
    #expect(abs(rms(cl[24_000...]) / rms(cr[24_000...]) - 1) < 0.1)
    let ratio = rms(cl[24_000...]) / rms(centre[24_000...])
    #expect(ratio > 0.7 && ratio < 1.4, "centre level ratio \(ratio)")
    #expect(cl.allSatisfy { $0.isFinite } && cr.allSatisfy { $0.isFinite })
}

@Test func speakerGainTurnsOneVirtualSpeakerDown() throws {
    var s = SurroundSettings(enabled: true)
    s.intensity = 1
    s.bass = 0
    let left = noise(48_000), silent = [Float](repeating: 0, count: 48_000)
    let normal = rms(try surroundOutput(s, left: left, right: silent).0[24_000...])
    s.speakerGains[VirtualSpeaker.frontLeft.rawValue] = SurroundSettings.speakerGainRange.lowerBound
    let quieter = rms(try surroundOutput(s, left: left, right: silent).0[24_000...])
    #expect(quieter < normal * 0.8)
}

@Test func chainRunsSurroundOnlyWhenEnabledAndHotkeyToggles() throws {
    var s = quiet()
    s.eqEnabled = false
    let input = sine(440, amplitude: 0.3, frames: 4_800)
    let chain = try EffectChain(sampleRate: rate, maxFrames: 512)
    chain.apply(s)
    #expect(run(chain, input) == input)

    HotKeyAction.toggleSurround.apply(to: &s)
    #expect(s.surround.enabled)
    chain.apply(s)
    let (l, r) = process(input, [Float](repeating: 0, count: input.count)) { chain.process(left: $0, right: $1, frames: $2) }
    #expect(rms(r[2_400...]) > 0.001 && l != input)
}

@Test(arguments: [44_100.0, 48_000, 88_200, 96_000, 176_400, 192_000])
func chainStartsWithSurroundAtCommonDeviceRates(sampleRate: Double) throws {
    let chain = try EffectChain(sampleRate: sampleRate, maxFrames: 512)
    var s = quiet()
    s.surround.enabled = true
    chain.apply(s)
    let input = noise(4_096)
    let out = process(input, input) { chain.process(left: $0, right: $1, frames: $2) }
    #expect(out.0.allSatisfy { $0.isFinite } && rms(out.0[2_048...]) > 0.01)
}
