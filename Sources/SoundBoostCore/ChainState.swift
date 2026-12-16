import Synchronization

/// A Float shared between the UI thread (writer) and the audio thread (reader) without locks.
final class AtomicFloat: Sendable {
    private let bits: Atomic<UInt32>

    init(_ value: Float) { bits = Atomic(value.bitPattern) }

    var value: Float { Float(bitPattern: bits.load(ordering: .relaxed)) }

    func store(_ value: Float) { bits.store(value.bitPattern, ordering: .relaxed) }
}

/// The switches and levels the audio thread reads on every buffer.
final class ChainState: Sendable {
    let enabled = Atomic<Bool>(true)
    let headphoneEQ = Atomic<Bool>(false)
    let eq = Atomic<Bool>(false)
    let eq31 = Atomic<Bool>(false)
    let clarity = Atomic<Bool>(false)
    let multiband = Atomic<Bool>(false)
    let phaseInvert = Atomic<Bool>(false)
    let surround = Atomic<Bool>(false)
    let pitch = Atomic<Bool>(false)
    let nightMode = Atomic<Bool>(false)
    let spatial = Atomic<Bool>(false)
    let width = Atomic<Bool>(false)
    let ambience = Atomic<Bool>(false)
    let reverb = Atomic<Bool>(false)
    let delay = Atomic<Bool>(false)
    let sleepWhenIdle = Atomic<Bool>(true)

    let spatialAmount = AtomicFloat(0)
    let widthAmount = AtomicFloat(1)
    let balance = AtomicFloat(0)
    let gain = AtomicFloat(1)
    let preamp = AtomicFloat(1)
}
