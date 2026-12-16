import Testing
@testable import SoundBoostCore

@Test func outputFallsBackToSystemDefaultWhenMissing() throws {
    let defaultUID = try #require(OutputDevices.defaultOutputUID())
    #expect(try SystemAudioEngine.resolveOutput(nil) == defaultUID)
    #expect(try SystemAudioEngine.resolveOutput("unplugged-headphones") == defaultUID)
    #expect(try SystemAudioEngine.resolveOutput(defaultUID) == defaultUID)
    #expect(SystemAudioEngine.ownProcessObject() != nil)
}

@Test func renderContextSleepsWhenIdleOnlyIfEnabled() throws {
    let chain = try EffectChain(sampleRate: 1_000, maxFrames: 512)
    let context = RenderContext(chain: chain, capacity: 1_024, idleSeconds: 1)
    let silentIn = TestBufferList([[Float](repeating: 0, count: 1_200)], channels: 2)
    let loudIn = TestBufferList([[Float](repeating: 0.3, count: 1_200)], channels: 2)
    let out = TestBufferList([[Float](repeating: 0, count: 1_200)], channels: 2)
    func render(_ input: TestBufferList) { context.render(input: input.list.unsafePointer, output: out.list.unsafeMutablePointer) }

    var s = AudioSettings()
    s.sleepWhenIdle = true
    chain.apply(s)
    render(silentIn); render(silentIn)
    #expect(context.isSleeping)
    render(loudIn)
    #expect(!context.isSleeping)
    #expect(out.samples(0).contains { $0 != 0 })

    s.sleepWhenIdle = false
    chain.apply(s)
    render(silentIn); render(silentIn)
    #expect(!context.isSleeping)
}
