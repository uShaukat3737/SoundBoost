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
    /// Peaks below this (-80 dBFS) count as silence, which keeps the last headroom reading.
    static let silence: Float = 0.000_1

    private let holdFrames: Int
    private let releaseCoefficient: Float
    private var gain: Float = 1
    private var holdRemaining = 0
    private var heldPeak: Float = 0
    private var peakHoldRemaining = 0
    private let reportedPeak = AtomicFloat(0)

    /// How far the loudest peak of the last `holdSeconds` can rise before it is limited, in dB
    /// (negative: already being limited by that much). Kept through silence; nil until something plays.
    /// Safe to read from any thread.
    public var headroomDB: Float? {
        let peak = reportedPeak.value
        return peak < Self.silence ? nil : 20 * log10(Self.ceiling / peak)
    }

    /// The boost at which the current audio starts being limited, kept within the slider. With no
    /// reading yet, the slider's start: no boost, the Mac's own maximum.
    public static func limitPoint(boostDB: Float, headroomDB: Float?, in range: ClosedRange<Float>) -> Float {
        guard let headroomDB else { return range.lowerBound }
        return min(max(boostDB + headroomDB, range.lowerBound), range.upperBound)
    }

    public init(sampleRate: Double) {
        holdFrames = Int(Self.holdSeconds * sampleRate)
        releaseCoefficient = Float(exp(-1 / (Self.releaseSeconds * sampleRate)))
    }

    public func process(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        var bufferPeak: Float = 0
        for i in 0..<frames {
            if !left[i].isFinite { left[i] = 0 }
            if !right[i].isFinite { right[i] = 0 }
            let level = max(abs(left[i]), abs(right[i]))
            bufferPeak = max(bufferPeak, level)
            updateGain(level: level)
            guard gain < 1 else { continue }
            // Clamp too: x * (ceiling / |x|) can round one ulp above the ceiling.
            left[i] = min(max(left[i] * gain, -Self.ceiling), Self.ceiling)
            right[i] = min(max(right[i] * gain, -Self.ceiling), Self.ceiling)
        }
        report(bufferPeak, frames: frames)
    }

    /// Holds the loudest peak for `holdSeconds`, like the gain, so the reading doesn't flicker.
    private func report(_ bufferPeak: Float, frames: Int) {
        guard bufferPeak >= Self.silence else { return }
        if bufferPeak >= heldPeak || peakHoldRemaining <= 0 {
            heldPeak = bufferPeak
            peakHoldRemaining = holdFrames
        } else {
            peakHoldRemaining -= frames
        }
        reportedPeak.store(heldPeak)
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
