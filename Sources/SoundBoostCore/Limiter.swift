import Foundation

/// Stereo-linked brickwall limiter: instant attack, exponential release, no lookahead.
/// Because the envelope is always ≥ the current sample, output can never exceed `ceiling`.
/// Non-finite samples (NaN/inf from a misbehaving stage) are replaced with silence.
public final class Limiter: @unchecked Sendable {
    public static let ceiling: Float = 0.98
    public static let releaseSeconds: Double = 0.08

    private let releaseCoefficient: Float
    private var envelope: Float = 0

    public init(sampleRate: Double) {
        releaseCoefficient = Float(exp(-1 / (Self.releaseSeconds * sampleRate)))
    }

    public func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames {
            if !left[i].isFinite { left[i] = 0 }
            if !right[i].isFinite { right[i] = 0 }
            let level = max(abs(left[i]), abs(right[i]))
            envelope = max(level, envelope * releaseCoefficient)
            guard envelope > Self.ceiling else { continue }
            let gain = Self.ceiling / envelope
            // Clamp too: x * (ceiling / |x|) can round one ulp above the ceiling.
            left[i] = min(max(left[i] * gain, -Self.ceiling), Self.ceiling)
            right[i] = min(max(right[i] * gain, -Self.ceiling), Self.ceiling)
        }
    }
}
