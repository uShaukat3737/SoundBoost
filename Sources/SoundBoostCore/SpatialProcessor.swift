/// Widens the stereo image by adding a delayed copy of the side (L−R) signal.
/// Mid (mono) content is never touched, so the result stays mono-compatible.
/// Owns a fixed delay line; `process` never allocates.
public final class SpatialProcessor: @unchecked Sendable {
    public static let defaultDelayMs: Double = 12

    let delayFrames: Int
    private let line: UnsafeMutablePointer<Float>
    private var writeIndex = 0

    public init(sampleRate: Double, delayMs: Double = defaultDelayMs) {
        delayFrames = max(1, Int(sampleRate * delayMs / 1_000))
        line = .allocate(capacity: delayFrames)
        line.initialize(repeating: 0, count: delayFrames)
    }

    deinit { line.deallocate() }

    public func process(amount: Float, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames {
            let mid = (left[i] + right[i]) * 0.5
            let side = (left[i] - right[i]) * 0.5
            let delayed = line[writeIndex]
            line[writeIndex] = side
            writeIndex = writeIndex + 1 == delayFrames ? 0 : writeIndex + 1
            let wide = side + amount * delayed
            left[i] = mid + wide
            right[i] = mid - wide
        }
    }
}
