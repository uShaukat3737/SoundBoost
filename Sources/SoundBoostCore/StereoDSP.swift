import Foundation

/// Allocation-free stereo processing, safe to call on the real-time audio thread.
public enum StereoDSP {
    /// Mid/side width: 0 = mono, 1 = unchanged, 2 = double side level.
    public static func applyWidth(_ width: Float, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames {
            let mid = (left[i] + right[i]) * 0.5
            let side = (left[i] - right[i]) * 0.5 * width
            left[i] = mid + side
            right[i] = mid - side
        }
    }

    public static func linearGain(db: Float) -> Float {
        db == 0 ? 1 : powf(10, db / 20)
    }

    public static func applyGain(_ gain: Float, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames {
            left[i] *= gain
            right[i] *= gain
        }
    }

    /// Balance law: -1 = left only, 0 = unchanged, 1 = right only. The centre keeps full level.
    public static func applyBalance(_ balance: Float, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        let leftGain = min(1, 1 - balance)
        let rightGain = min(1, 1 + balance)
        for i in 0..<frames {
            left[i] *= leftGain
            right[i] *= rightGain
        }
    }

    /// Phase invert: flips the right channel's polarity (fixes miswired speakers).
    public static func invertRight(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        for i in 0..<frames { right[i] = -right[i] }
    }
}
