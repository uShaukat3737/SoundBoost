import AVFoundation

/// Renders an audio file through the effect chain into a new file ("File Boost").
/// AAC (.m4a) up to 48 kHz, lossless WAV above that (the AAC encoder's limit).
public enum FileBooster {
    public enum Error: Swift.Error, Equatable {
        case unreadable, writeFailed, cancelled
    }

    static let chunkFrames: AVAudioFrameCount = 4_096
    static let aacMaxSampleRate: Double = 48_000
    static let aacBitRate = 256_000
    static let tailSeconds: Double = 3
    static let suffix = "SoundBoost"

    /// "<name> (SoundBoost).m4a" next to the input, numbered so an existing file is never overwritten.
    public static func outputURL(for input: URL, sampleRate: Double) -> URL {
        outputURL(for: input, extension: sampleRate > aacMaxSampleRate ? "wav" : "m4a")
    }

    static func outputURL(for input: URL, extension ext: String) -> URL {
        let folder = input.deletingLastPathComponent()
        let base = input.deletingPathExtension().lastPathComponent
        var n = 1
        while true {
            let label = n == 1 ? suffix : "\(suffix) \(n)"
            let candidate = folder.appendingPathComponent("\(base) (\(label)).\(ext)")
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            n += 1
        }
    }

    public static func sampleRate(of url: URL) -> Double? {
        (try? AVAudioFile(forReading: url))?.processingFormat.sampleRate
    }

    /// `progress` gets 0...1 and returns false to cancel; a cancelled or failed output is deleted.
    public static func boost(_ input: URL, to output: URL, settings: AudioSettings, progress: (Double) -> Bool) throws {
        guard let source = try? AVAudioFile(forReading: input) else { throw Error.unreadable }
        let rate = source.processingFormat.sampleRate
        guard let chain = try? EffectChain(sampleRate: rate, maxFrames: Int(chunkFrames)),
              let stereo = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
              let inBuffer = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: chunkFrames),
              let outBuffer = AVAudioPCMBuffer(pcmFormat: stereo, frameCapacity: chunkFrames) else { throw Error.unreadable }
        var fileSettings = settings
        fileSettings.enabled = true
        chain.apply(fileSettings)

        let destination: AVAudioFile
        do {
            destination = try AVAudioFile(forWriting: output, settings: writeSettings(sampleRate: rate),
                                          commonFormat: .pcmFormatFloat32, interleaved: false)
        } catch { throw Error.writeFailed }

        do {
            try render(source, through: chain, into: destination, buffers: (inBuffer, outBuffer),
                       tail: hasTail(fileSettings) ? tailSeconds : 0, progress: progress)
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw error
        }
    }

    private static func render(_ source: AVAudioFile, through chain: EffectChain, into destination: AVAudioFile,
                               buffers: (in: AVAudioPCMBuffer, out: AVAudioPCMBuffer), tail: Double,
                               progress: (Double) -> Bool) throws {
        let total = Double(source.length)
        var tailFrames = AVAudioFramePosition(tail * source.processingFormat.sampleRate)
        while source.framePosition < source.length || tailFrames > 0 {
            guard progress(min(1, Double(source.framePosition) / max(1, total))) else { throw Error.cancelled }
            let frames: AVAudioFrameCount
            if source.framePosition < source.length {
                do { try source.read(into: buffers.in, frameCount: chunkFrames) } catch { throw Error.unreadable }
                frames = buffers.in.frameLength
                guard frames > 0 else { break }
                copyStereo(from: buffers.in, to: buffers.out, frames: frames)
            } else {
                frames = AVAudioFrameCount(min(AVAudioFramePosition(chunkFrames), tailFrames))
                tailFrames -= AVAudioFramePosition(frames)
                silence(buffers.out, frames: frames)
            }
            guard let channels = buffers.out.floatChannelData else { throw Error.writeFailed }
            chain.process(left: channels[0], right: channels[1], frames: Int(frames))
            buffers.out.frameLength = frames
            do { try destination.write(from: buffers.out) } catch { throw Error.writeFailed }
        }
        _ = progress(1)
    }

    /// Mono is duplicated; for more than two channels the first two are used.
    private static func copyStereo(from input: AVAudioPCMBuffer, to output: AVAudioPCMBuffer, frames: AVAudioFrameCount) {
        guard let src = input.floatChannelData, let dst = output.floatChannelData else { return }
        let right = input.format.channelCount > 1 ? 1 : 0
        dst[0].update(from: src[0], count: Int(frames))
        dst[1].update(from: src[right], count: Int(frames))
    }

    private static func silence(_ buffer: AVAudioPCMBuffer, frames: AVAudioFrameCount) {
        guard let channels = buffer.floatChannelData else { return }
        for ch in 0..<2 { channels[ch].update(repeating: 0, count: Int(frames)) }
    }

    private static func hasTail(_ s: AudioSettings) -> Bool {
        s.reverb.enabled || s.delay.enabled || s.ambience.enabled
    }

    private static func writeSettings(sampleRate: Double) -> [String: Any] {
        if sampleRate > aacMaxSampleRate {
            return [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 2,
                    AVLinearPCMBitDepthKey: 24, AVLinearPCMIsFloatKey: false]
        }
        return [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: aacBitRate]
    }
}
