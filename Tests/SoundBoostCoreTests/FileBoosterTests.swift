import AVFoundation
import Testing
@testable import SoundBoostCore

func tempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SoundBoostTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

func writeWAV(_ url: URL, samples: [Float], channels: AVAudioChannelCount = 1, sampleRate: Double = 44_100) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels)!
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
    buffer.frameLength = AVAudioFrameCount(samples.count)
    for ch in 0..<Int(channels) { buffer.floatChannelData![ch].update(from: samples, count: samples.count) }
    try file.write(from: buffer)
}

@Test func fileBoostRejectsUnreadableInputAndNeverOverwrites() throws {
    let dir = try tempDir()
    let junk = dir.appendingPathComponent("notes.mp3")
    try Data("not audio".utf8).write(to: junk)
    #expect(throws: FileBooster.Error.unreadable) {
        try FileBooster.boost(junk, to: dir.appendingPathComponent("out.m4a"), settings: AudioSettings()) { _ in true }
    }

    let song = dir.appendingPathComponent("song.wav")
    try writeWAV(song, samples: [Float](repeating: 0, count: 100))
    let first = FileBooster.outputURL(for: song, sampleRate: 44_100)
    #expect(first.lastPathComponent == "song (SoundBoost).m4a")
    try Data().write(to: first)
    #expect(FileBooster.outputURL(for: song, sampleRate: 44_100).lastPathComponent == "song (SoundBoost 2).m4a")
    #expect(FileBooster.outputURL(for: song, sampleRate: 96_000).pathExtension == "wav")

    let cancelled = dir.appendingPathComponent("cancelled.m4a")
    #expect(throws: FileBooster.Error.cancelled) {
        try FileBooster.boost(song, to: cancelled, settings: AudioSettings()) { _ in false }
    }
    #expect(!FileManager.default.fileExists(atPath: cancelled.path))
}

@Test func fileBoostWritesALouderFileOfTheSameLength() throws {
    let dir = try tempDir()
    let song = dir.appendingPathComponent("quiet.wav")
    let input = (0..<44_100).map { 0.05 * Float(sin(2 * Double.pi * 440 * Double($0) / 44_100)) }
    try writeWAV(song, samples: input)
    var s = AudioSettings()
    s.boostDB = 12
    let out = FileBooster.outputURL(for: song, sampleRate: 44_100)
    var reported: [Double] = []
    try FileBooster.boost(song, to: out, settings: s) { reported.append($0); return true }

    let file = try AVAudioFile(forReading: out)
    #expect(file.processingFormat.channelCount == 2)
    #expect(abs(Double(file.length) - 44_100) < 44_100 * 0.05)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: buffer)
    let left = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    #expect(rms(left[10_000..<40_000]) > rms(input[10_000..<40_000]) * 3)
    #expect(reported.last == 1)
}
