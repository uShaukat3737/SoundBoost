import Foundation

/// The five virtual speakers 3D Surround places around the listener (ITU 5.0 layout).
public enum VirtualSpeaker: Int, CaseIterable, Sendable {
    case frontLeft, frontRight, center, surroundLeft, surroundRight

    /// Degrees; negative is to the left.
    public var azimuth: Float {
        switch self {
        case .frontLeft: return -30
        case .frontRight: return 30
        case .center: return 0
        case .surroundLeft: return -110
        case .surroundRight: return 110
        }
    }

    public var title: String {
        switch self {
        case .frontLeft: return "Front left"
        case .frontRight: return "Front right"
        case .center: return "Centre"
        case .surroundLeft: return "Surround left"
        case .surroundRight: return "Surround right"
        }
    }
}

/// What the listener is using; picks Apple's headphone (HRTF) or speaker rendering.
public enum SpeakerType: String, Codable, CaseIterable, Sendable {
    case headphones, builtInSpeakers, externalSpeakers

    public var title: String {
        switch self {
        case .headphones: return "Headphones"
        case .builtInSpeakers: return "Mac speakers"
        case .externalSpeakers: return "External speakers"
        }
    }
}

public struct SurroundSettings: Codable, Equatable, Sendable {
    public static let speakerGainRange: ClosedRange<Float> = -12...6

    public var enabled: Bool
    public var speakerType = SpeakerType.headphones
    /// 0 = untouched stereo, 1 = fully virtualised.
    public var intensity: Float = 0.7
    /// 0...1, a low shelf on the virtualised sound.
    public var bass: Float = 0.3
    /// dB per `VirtualSpeaker`.
    public var speakerGains = [Float](repeating: 0, count: VirtualSpeaker.allCases.count)

    public init(enabled: Bool = false) {
        self.enabled = enabled
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, speakerType, intensity, bass, speakerGains
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SurroundSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        speakerType = try c.decodeIfPresent(SpeakerType.self, forKey: .speakerType) ?? d.speakerType
        intensity = try c.decodeIfPresent(Float.self, forKey: .intensity) ?? d.intensity
        bass = try c.decodeIfPresent(Float.self, forKey: .bass) ?? d.bass
        speakerGains = try c.decodeIfPresent([Float].self, forKey: .speakerGains) ?? d.speakerGains
    }

    func clamped() -> SurroundSettings {
        var c = self
        c.intensity = clamp(intensity, to: 0...1)
        c.bass = clamp(bass, to: 0...1)
        c.speakerGains = VirtualSpeaker.allCases.map { speaker in
            speaker.rawValue < speakerGains.count ? clamp(speakerGains[speaker.rawValue], to: Self.speakerGainRange) : 0
        }
        return c
    }
}

/// Passive stereo → 5.0 upmix: fronts get L/R, the centre gets some mid, the surrounds get the side signal.
public enum Upmix {
    static let centreLevel: Float = 0.5
    static let surroundLevel: Float = 0.7

    public static func render(_ speaker: VirtualSpeaker, left: UnsafePointer<Float>, right: UnsafePointer<Float>,
                              into out: UnsafeMutablePointer<Float>, frames: Int) {
        switch speaker {
        case .frontLeft: out.update(from: left, count: frames)
        case .frontRight: out.update(from: right, count: frames)
        case .center: for i in 0..<frames { out[i] = centreLevel * (left[i] + right[i]) * 0.5 }
        case .surroundLeft: for i in 0..<frames { out[i] = surroundLevel * (left[i] - right[i]) * 0.5 }
        case .surroundRight: for i in 0..<frames { out[i] = -surroundLevel * (left[i] - right[i]) * 0.5 }
        }
    }
}
