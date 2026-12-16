import AVFoundation
import UniformTypeIdentifiers

/// File Boost for movies: the audio track is decoded, run through File Boost, and put back
/// next to the original video track(s), which are copied without re-encoding.
public enum VideoBooster {
    public enum Error: Swift.Error, Equatable {
        case noAudioTrack, exportFailed
    }

    /// Progress split: decoding, boosting, then writing the movie.
    static let decodeShare = 0.2
    static let boostShare = 0.7

    public static func isVideo(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) ?? false
    }

    /// "<name> (SoundBoost).<same extension>" next to the input.
    public static func outputURL(for input: URL) -> URL {
        FileBooster.outputURL(for: input, extension: input.pathExtension)
    }

    /// `progress` gets 0...1 and returns false to cancel; a cancelled or failed output is deleted.
    // ponytail: audio above 48 kHz fails (File Boost writes WAV there, which movies can't carry); rare in video.
    public static func boost(_ input: URL, to output: URL, settings: AudioSettings, progress: (Double) -> Bool) async throws {
        let asset = AVURLAsset(url: input)
        guard (try? await asset.load(.isReadable)) == true else { throw FileBooster.Error.unreadable }
        guard let audio = try await asset.loadTracks(withMediaType: .audio).first else { throw Error.noAudioTrack }

        let work = FileManager.default.temporaryDirectory.appendingPathComponent("SoundBoost-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let decoded = work.appendingPathComponent("audio.caf"), boosted = work.appendingPathComponent("boosted.m4a")

        do {
            try MovieAudio.decode(audio, of: asset, to: decoded)
            guard progress(decodeShare) else { throw FileBooster.Error.cancelled }
            try FileBooster.boost(decoded, to: boosted, settings: settings) { progress(decodeShare + boostShare * $0) }
            guard progress(decodeShare + boostShare) else { throw FileBooster.Error.cancelled }
            try await remux(video: asset, audio: AVURLAsset(url: boosted), to: output)
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw error
        }
        _ = progress(1)
    }

    private static func remux(video: AVURLAsset, audio: AVURLAsset, to output: URL) async throws {
        let composition = AVMutableComposition()
        let duration = try await video.load(.duration)
        let range = CMTimeRange(start: .zero, duration: duration)
        for track in try await video.loadTracks(withMediaType: .video) {
            let copy = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
            try copy?.insertTimeRange(range, of: track, at: .zero)
            copy?.preferredTransform = try await track.load(.preferredTransform)
        }
        guard let boostedTrack = try await audio.loadTracks(withMediaType: .audio).first else { throw Error.exportFailed }
        // File Boost may add an effects tail; the movie keeps its own length.
        let audioRange = CMTimeRange(start: .zero, duration: min(duration, try await audio.load(.duration)))
        let audioCopy = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        try audioCopy?.insertTimeRange(audioRange, of: boostedTrack, at: .zero)

        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw Error.exportFailed
        }
        do {
            try await session.export(to: output, as: fileType(for: output))
        } catch {
            throw Error.exportFailed
        }
    }

    static func fileType(for url: URL) -> AVFileType {
        switch url.pathExtension.lowercased() {
        case "mp4": return .mp4
        case "m4v": return .m4v
        default: return .mov
        }
    }
}

/// Decodes one audio track to a float PCM file.
enum MovieAudio {
    static func decode(_ track: AVAssetTrack, of asset: AVAsset, to url: URL) throws {
        guard let reader = try? AVAssetReader(asset: asset) else { throw FileBooster.Error.unreadable }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMIsFloatKey: true, AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsNonInterleaved: true, AVLinearPCMIsBigEndianKey: false])
        reader.add(output)
        guard reader.startReading() else { throw FileBooster.Error.unreadable }

        var file: AVAudioFile?
        while let sample = output.copyNextSampleBuffer() {
            let frames = CMSampleBufferGetNumSamples(sample)
            guard frames > 0, let description = CMSampleBufferGetFormatDescription(sample) else { continue }
            let format = AVAudioFormat(cmAudioFormatDescription: description)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else {
                throw FileBooster.Error.unreadable
            }
            buffer.frameLength = AVAudioFrameCount(frames)
            guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(frames),
                                                               into: buffer.mutableAudioBufferList) == noErr else {
                throw FileBooster.Error.unreadable
            }
            if file == nil { file = try AVAudioFile(forWriting: url, settings: format.settings) }
            try file?.write(from: buffer)
        }
        guard reader.status == .completed, file != nil else { throw FileBooster.Error.unreadable }
    }
}
