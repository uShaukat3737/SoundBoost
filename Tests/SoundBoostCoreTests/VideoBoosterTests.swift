import AVFoundation
import Testing
@testable import SoundBoostCore

/// Writes a small H.264 movie (64×64, 10 fps), optionally with a 440 Hz AAC track.
/// Audio and video are appended interleaved: AVAssetWriter stalls one input while the other lags.
func makeMovie(_ url: URL, seconds: Double = 1, audioAmplitude: Float? = 0.1) async throws {
    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let size = 64, fps = 10, rate = 44_100, chunk = 4_410
    let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size, AVVideoHeightKey: size])
    video.expectsMediaDataInRealTime = true
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: size,
        kCVPixelBufferHeightKey as String: size])
    writer.add(video)
    let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000])
    audio.expectsMediaDataInRealTime = true
    if audioAmplitude != nil { writer.add(audio) }
    #expect(writer.startWriting())
    writer.startSession(atSourceTime: .zero)
    let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 2)!

    // One video frame per 1/10 s, and one 0.1 s audio chunk alongside it.
    for frame in 0..<Int(seconds * Double(fps)) {
        if let amplitude = audioAmplitude {
            while !audio.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
            let position = frame * chunk
            let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(chunk))!
            pcm.frameLength = AVAudioFrameCount(chunk)
            for ch in 0..<2 {
                for i in 0..<chunk { pcm.floatChannelData![ch][i] = amplitude * sin(2 * .pi * 440 * Float(position + i) / Float(rate)) }
            }
            var sample: CMSampleBuffer?
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(rate)),
                                            presentationTimeStamp: CMTime(value: CMTimeValue(position), timescale: CMTimeScale(rate)),
                                            decodeTimeStamp: .invalid)
            CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil,
                                 formatDescription: format.formatDescription, sampleCount: chunk, sampleTimingEntryCount: 1,
                                 sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample)
            CMSampleBufferSetDataBufferFromAudioBufferList(sample!, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil,
                                                           flags: 0, bufferList: pcm.audioBufferList)
            audio.append(sample!)
        }
        while !video.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        CVPixelBufferLockBaseAddress(buffer!, [])
        memset(CVPixelBufferGetBaseAddress(buffer!), Int32(frame * 20 % 255), CVPixelBufferGetDataSize(buffer!))
        CVPixelBufferUnlockBaseAddress(buffer!, [])
        adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
    }
    video.markAsFinished()
    if audioAmplitude != nil { audio.markAsFinished() }
    await writer.finishWriting()
    #expect(writer.status == .completed, "\(String(describing: writer.error))")
}

/// RMS of a movie's audio, decoded to float.
func movieAudioRMS(_ url: URL) async throws -> Float {
    let asset = AVURLAsset(url: url)
    let track = try #require(try await asset.loadTracks(withMediaType: .audio).first)
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMIsFloatKey: true, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsNonInterleaved: false])
    reader.add(output)
    reader.startReading()
    var sum: Double = 0, count = 0
    while let buffer = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(buffer) {
        var length = 0
        var pointer: UnsafeMutablePointer<CChar>?
        CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer)
        let floats = UnsafeRawPointer(pointer!).assumingMemoryBound(to: Float.self)
        for i in 0..<(length / 4) { sum += Double(floats[i] * floats[i]) }
        count += length / 4
    }
    return Float((sum / Double(max(count, 1))).squareRoot())
}

@Test func videoBoostRejectsUnreadableAndSilentMovies() async throws {
    let dir = try tempDir()
    let junk = dir.appendingPathComponent("clip.mov")
    try Data("not a movie".utf8).write(to: junk)
    await #expect(throws: FileBooster.Error.unreadable) {
        try await VideoBooster.boost(junk, to: dir.appendingPathComponent("out.mov"), settings: AudioSettings()) { _ in true }
    }
    let silent = dir.appendingPathComponent("silent.mov")
    try await makeMovie(silent, audioAmplitude: nil)
    let out = dir.appendingPathComponent("silent out.mov")
    await #expect(throws: VideoBooster.Error.noAudioTrack) {
        try await VideoBooster.boost(silent, to: out, settings: AudioSettings()) { _ in true }
    }
    #expect(!FileManager.default.fileExists(atPath: out.path))
}

@Test func videoBoostDetectsMoviesAndKeepsTheirExtension() throws {
    #expect(VideoBooster.isVideo(URL(fileURLWithPath: "/a/clip.mov")))
    #expect(VideoBooster.isVideo(URL(fileURLWithPath: "/a/clip.MP4")))
    #expect(!VideoBooster.isVideo(URL(fileURLWithPath: "/a/song.mp3")))
    #expect(!VideoBooster.isVideo(URL(fileURLWithPath: "/a/noext")))
    let dir = try tempDir()
    #expect(VideoBooster.outputURL(for: dir.appendingPathComponent("clip.mp4")).lastPathComponent == "clip (SoundBoost).mp4")
}

@Test func videoBoostRaisesAudioAndKeepsVideo() async throws {
    let dir = try tempDir()
    let input = dir.appendingPathComponent("clip.mov"), output = dir.appendingPathComponent("clip boosted.mov")
    try await makeMovie(input, seconds: 2)
    var s = AudioSettings()
    s.eqEnabled = false
    s.boostDB = 6
    var last = 0.0
    try await VideoBooster.boost(input, to: output, settings: s) { last = $0; return true }
    #expect(last == 1)

    let before = try await movieAudioRMS(input), after = try await movieAudioRMS(output)
    #expect(after > before * 1.5, "rms \(before) → \(after)")
    let asset = AVURLAsset(url: output)
    let videoTracks = try await asset.loadTracks(withMediaType: .video)
    #expect(videoTracks.count == 1)
    let duration = try await asset.load(.duration).seconds
    #expect(abs(duration - 2) < 0.2)

    let cancelled = dir.appendingPathComponent("cancelled.mov")
    await #expect(throws: FileBooster.Error.cancelled) {
        try await VideoBooster.boost(input, to: cancelled, settings: s) { _ in false }
    }
    #expect(!FileManager.default.fileExists(atPath: cancelled.path))
}
