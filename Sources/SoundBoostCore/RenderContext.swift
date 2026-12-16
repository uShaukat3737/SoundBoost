import CoreAudio
import Synchronization

/// Everything the real-time IOProc touches; owned by the block, so it outlives `stop()` safely.
final class RenderContext: @unchecked Sendable {
    let chain: EffectChain
    /// One per separately-tapped app; their streams are the last input buffers.
    let appGains: [AtomicFloat]
    private let gains: UnsafeMutableBufferPointer<Float>
    private let appLeft: UnsafeMutablePointer<Float>
    private let appRight: UnsafeMutablePointer<Float>
    private let capacity: Int
    private let left: UnsafeMutablePointer<Float>
    private let right: UnsafeMutablePointer<Float>
    private var idle: IdleDetector
    private let sleeping = Atomic<Bool>(false)

    /// True while "sleep when idle" is skipping the effect chain.
    var isSleeping: Bool { sleeping.load(ordering: .relaxed) }

    init(chain: EffectChain, capacity: Int, appGains: [AtomicFloat] = [], idleSeconds: Double = IdleDetector.defaultIdleSeconds) {
        self.chain = chain
        self.appGains = appGains
        gains = .allocate(capacity: appGains.count)
        appLeft = .allocate(capacity: capacity)
        appRight = .allocate(capacity: capacity)
        self.capacity = capacity
        idle = IdleDetector(sampleRate: chain.sampleRate, idleSeconds: idleSeconds)
        left = .allocate(capacity: capacity)
        right = .allocate(capacity: capacity)
    }

    deinit {
        left.deallocate()
        right.deallocate()
        appLeft.deallocate()
        appRight.deallocate()
        gains.deallocate()
    }

    func render(input: UnsafePointer<AudioBufferList>, output: UnsafeMutablePointer<AudioBufferList>) {
        let outputs = UnsafeMutableAudioBufferListPointer(output)
        guard let first = outputs.first else { return }
        let frames = min(BufferIO.capacity(of: first), capacity)
        BufferIO.readStereo(from: input, left: left, right: right, frames: frames)
        mixApps(input: input, frames: frames)
        let isIdle = idle.update(left: left, right: right, frames: frames)
        let sleep = isIdle && chain.sleepWhenIdle
        sleeping.store(sleep, ordering: .relaxed)
        // Asleep: the input is silent, so pass it straight through and skip the effects.
        if !sleep { chain.process(left: left, right: right, frames: frames) }
        BufferIO.writeStereo(left: left, right: right, frames: frames, to: output)
    }

    private func mixApps(input: UnsafePointer<AudioBufferList>, frames: Int) {
        guard !appGains.isEmpty else { return }
        for (i, gain) in appGains.enumerated() { gains[i] = gain.value }
        let firstTap = Int(input.pointee.mNumberBuffers) - appGains.count
        TapMix.mix(from: input, firstTap: firstTap, gains: UnsafeBufferPointer(gains),
                   left: appLeft, right: appRight, frames: frames)
        for i in 0..<frames {
            left[i] += appLeft[i]
            right[i] += appRight[i]
        }
    }
}
