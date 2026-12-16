import CoreAudio
import Foundation
import Testing
@testable import SoundBoostCore

@Test func audioProcessListIncludesThisProcess() throws {
    let me = try #require(SystemAudioEngine.ownProcessObject())
    let processes = AudioProcesses.all()
    let mine = try #require(processes.first { $0.objectID == me })
    #expect(mine.pid == getpid())
}

@Test func helperProcessesGroupUnderTheirApp() {
    let processes = [
        AudioProcess(objectID: 1, pid: 10, bundleID: "com.google.Chrome", isPlaying: false),
        AudioProcess(objectID: 2, pid: 11, bundleID: "com.google.Chrome.helper", isPlaying: true),
        AudioProcess(objectID: 3, pid: 12, bundleID: "com.spotify.client", isPlaying: true),
        AudioProcess(objectID: 4, pid: 13, bundleID: "com.google.ChromeBeta", isPlaying: true),
        AudioProcess(objectID: 5, pid: 14, bundleID: "", isPlaying: true),
    ]
    let groups = AppGrouping.group(processes, appIDs: ["com.google.Chrome", "com.spotify.client", "com.google.ChromeBeta"])
    #expect(groups["com.google.Chrome"]?.map(\.objectID) == [1, 2])
    #expect(groups["com.spotify.client"]?.map(\.objectID) == [3])
    #expect(groups["com.google.ChromeBeta"]?.map(\.objectID) == [4])
    #expect(groups.values.flatMap { $0 }.allSatisfy { $0.objectID != 5 })
}

@Test func appTapPlanOnlyIncludesAdjustedRunningAppsInStableOrder() {
    let groups: [String: [AudioProcess]] = [
        "b.app": [AudioProcess(objectID: 7, pid: 1, bundleID: "b.app", isPlaying: true)],
        "a.app": [AudioProcess(objectID: 8, pid: 2, bundleID: "a.app", isPlaying: false)],
        "c.app": [AudioProcess(objectID: 9, pid: 3, bundleID: "c.app", isPlaying: true)],
    ]
    let plan = AppTapPlan.taps(volumes: ["a.app": 0.5, "b.app": 0, "c.app": 1, "gone.app": 0.2], groups: groups)
    #expect(plan.map(\.appID) == ["a.app", "b.app"])
    #expect(plan.map(\.processes) == [[8], [7]])
    let many = Dictionary(uniqueKeysWithValues: (0..<40).map { ("app\($0)", Float(0.5)) })
    let manyGroups = Dictionary(uniqueKeysWithValues: (0..<40).map { ("app\($0)", [AudioProcess(objectID: AudioObjectID($0 + 100), pid: 1, bundleID: "app\($0)", isPlaying: true)]) })
    #expect(AppTapPlan.taps(volumes: many, groups: manyGroups).count == AppTapPlan.maxApps)
}

@Test func appVolumesAreClampedAndBounded() {
    var s = AudioSettings()
    s.appVolumes = ["a": 9, "b": -1, "c": .nan, "d": 0.4]
    let c = s.clamped().appVolumes
    let expected: [String: Float] = ["a": AudioSettings.appVolumeRange.upperBound, "b": 0, "d": 0.4]
    #expect(c == expected)
}

@Test func tapMixSumsStreamsWithGainsAfterTheOffset() {
    let list = TestBufferList([[9, 9], [1, 2, 3, 4], [10, 20, 30, 40], [0.5, 0.5]], channels: 2)
    let gains: [Float] = [1, 0.5, 2]
    var left = [Float](repeating: 7, count: 2), right = [Float](repeating: 7, count: 2)
    left.withUnsafeMutableBufferPointer { l in right.withUnsafeMutableBufferPointer { r in
        gains.withUnsafeBufferPointer { g in
            TapMix.mix(from: list.list.unsafePointer, firstTap: 1, gains: g, left: l.baseAddress!, right: r.baseAddress!, frames: 2)
        }
    } }
    // Buffer 0 is the device's own input (skipped); the third tap is one frame long.
    let expectedLeft: [Float] = [7, 18], expectedRight: [Float] = [13, 24]
    #expect(left == expectedLeft)
    #expect(right == expectedRight)

    var empty = [Float](repeating: 7, count: 2), empty2 = empty
    empty.withUnsafeMutableBufferPointer { l in empty2.withUnsafeMutableBufferPointer { r in
        [Float(1)].withUnsafeBufferPointer { g in
            TapMix.mix(from: list.list.unsafePointer, firstTap: 9, gains: g, left: l.baseAddress!, right: r.baseAddress!, frames: 2)
        }
    } }
    let zeros: [Float] = [0, 0]
    #expect(empty == zeros && empty2 == zeros)
}

@Test func renderContextAddsAppStreamsWithTheirLiveGains() throws {
    let chain = try EffectChain(sampleRate: 48_000, maxFrames: 512)
    var s = quiet()
    s.enabled = false
    chain.apply(s)
    let gain = AtomicFloat(0.5)
    let context = RenderContext(chain: chain, capacity: 1_024, appGains: [gain])
    // Global tap (interleaved stereo 0.1) followed by one app tap (0.4).
    let input = TestBufferList([[Float](repeating: 0.1, count: 8), [Float](repeating: 0.4, count: 8)], channels: 2)
    let out = TestBufferList([[Float](repeating: 0, count: 8)], channels: 2)
    func firstSample() -> Float {
        context.render(input: input.list.unsafePointer, output: out.list.unsafeMutablePointer)
        return out.list[0].mData!.assumingMemoryBound(to: Float.self)[0]
    }
    #expect(abs(firstSample() - 0.3) < 1e-6)
    gain.store(0)
    #expect(abs(firstSample() - 0.1) < 1e-6)
}
