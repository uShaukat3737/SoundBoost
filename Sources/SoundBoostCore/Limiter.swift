import Foundation

/// Stereo-linked brickwall limiter with a hold: a peak above `ceiling` turns the sound down instantly,
/// the correction holds for `holdSeconds` (each new peak restarts the hold), then eases back to full
/// level over `releaseSeconds`. A one-off spike is caught, and quieter sound after it soon returns
/// to the boosted level, without the pumping of a fast release.
/// The gain never exceeds what the current sample allows, so output can never exceed `ceiling`.
/// Non-finite samples (NaN/inf from a misbehaving stage) are replaced with silence.
public final class Limiter: @unchecked Sendable {
    public static let ceiling: Float = 0.98
    public static let holdSeconds: Double = 3
    public static let releaseSeconds: Double = 0.5

    private let holdFrames: Int
    private let releaseCoefficient: Float
    private var gain: Float = 1
    private var holdRemaining = 0

    public init(sampleRate: Double) {
        holdFrames = Int(Self.holdSeconds * sampleRate)
        releaseCoefficient = Float(exp(-1 / (Self.releaseSeconds * sampleRate)))
    }

    public func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames {
            if !left[i].isFinite { left[i] = 0 }
            if !right[i].isFinite { right[i] = 0 }
            let level = max(abs(left[i]), abs(right[i]))
            updateGain(level: level)
            guard gain < 1 else { continue }
            // Clamp too: x * (ceiling / |x|) can round one ulp above the ceiling.
            left[i] = min(max(left[i] * gain, -Self.ceiling), Self.ceiling)
            right[i] = min(max(right[i] * gain, -Self.ceiling), Self.ceiling)
        }
    }

    private func updateGain(level: Float) {
        let allowed = level > Self.ceiling ? Self.ceiling / level : 1
        if allowed < 1 {
            // Anything over the limit keeps the sound down (at the deepest correction so far) and restarts the hold.
            gain = min(gain, allowed)
            holdRemaining = holdFrames
        } else if holdRemaining > 0 {
            holdRemaining -= 1
        } else {
            gain = min(allowed, 1 - (1 - gain) * releaseCoefficient)
        }
    }
}
