/// Tracks how long the input has been silent, for "sleep when idle".
/// Allocation-free; called on the real-time thread.
public struct IdleDetector: Sendable {
    /// About -100 dBFS: anything quieter counts as silence.
    public static let silenceThreshold: Float = 1e-5
    public static let defaultIdleSeconds: Double = 30

    private let idleAfterFrames: Int
    private var silentFrames = 0

    public init(sampleRate: Double, idleSeconds: Double = defaultIdleSeconds) {
        idleAfterFrames = max(1, Int(sampleRate * idleSeconds))
    }

    /// Returns true once the input has been silent for `idleSeconds`; false as soon as any sound arrives.
    public mutating func update(left: UnsafePointer<Float>, right: UnsafePointer<Float>, frames: Int) -> Bool {
        for i in 0..<frames where abs(left[i]) > Self.silenceThreshold || abs(right[i]) > Self.silenceThreshold {
            silentFrames = 0
            return false
        }
        silentFrames = min(silentFrames + frames, idleAfterFrames)
        return silentFrames >= idleAfterFrames
    }
}
