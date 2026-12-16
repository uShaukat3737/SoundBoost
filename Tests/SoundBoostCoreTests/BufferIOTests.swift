import CoreAudio
import Testing
@testable import SoundBoostCore

/// Builds an AudioBufferList whose buffers hold `buffers[i]` with `channels` interleaved channels each.
final class TestBufferList {
    let list: UnsafeMutableAudioBufferListPointer
    init(_ buffers: [[Float]], channels: Int) {
        list = AudioBufferList.allocate(maximumBuffers: max(1, buffers.count))
        list.count = buffers.count
        for (i, samples) in buffers.enumerated() {
            let data = UnsafeMutablePointer<Float>.allocate(capacity: samples.count)
            data.initialize(from: samples, count: samples.count)
            list[i] = AudioBuffer(mNumberChannels: UInt32(channels), mDataByteSize: UInt32(samples.count * 4), mData: data)
        }
    }
    func samples(_ i: Int) -> [Float] {
        let b = list[i]
        return Array(UnsafeBufferPointer(start: b.mData!.assumingMemoryBound(to: Float.self), count: Int(b.mDataByteSize) / 4))
    }
    deinit {
        for b in list { b.mData?.deallocate() }
        free(list.unsafeMutablePointer)
    }
}

func readStereo(_ t: TestBufferList, frames: Int) -> ([Float], [Float]) {
    process([Float](repeating: 9, count: frames), [Float](repeating: 9, count: frames)) {
        BufferIO.readStereo(from: t.list.unsafePointer, left: $0, right: $1, frames: $2)
    }
}

@Test func readGivesSilenceForEmptyListAndDuplicatesMono() {
    let (el, er) = readStereo(TestBufferList([], channels: 2), frames: 3)
    #expect(el == [0, 0, 0] && er == [0, 0, 0])

    let (ml, mr) = readStereo(TestBufferList([[0.1, 0.2, 0.3]], channels: 1), frames: 3)
    #expect(ml == [0.1, 0.2, 0.3] && mr == [0.1, 0.2, 0.3])

    let (sl, sr) = readStereo(TestBufferList([[0.1]], channels: 1), frames: 3)
    #expect(sl == [0.1, 0, 0] && sr == [0.1, 0, 0])
}

@Test func readTakesFirstTwoChannelsOfInterleavedAndPlanar() {
    let (il, ir) = readStereo(TestBufferList([[1, 2, 3, 4, 5, 6, 7, 8]], channels: 4), frames: 2)
    #expect(il == [1, 5] && ir == [2, 6])

    let (pl, pr) = readStereo(TestBufferList([[1, 2], [3, 4], [5, 6]], channels: 1), frames: 2)
    #expect(pl == [1, 2] && pr == [3, 4])
}

@Test func writeFillsFirstTwoChannelsSilencesTheRestAndRespectsShortBuffers() {
    let interleaved = TestBufferList([[Float](repeating: 9, count: 6)], channels: 3)
    _ = process([1, 2], [3, 4]) { BufferIO.writeStereo(left: $0, right: $1, frames: $2, to: interleaved.list.unsafeMutablePointer) }
    #expect(interleaved.samples(0) == [1, 3, 0, 2, 4, 0])

    let planar = TestBufferList([[9, 9], [9, 9], [9, 9]], channels: 1)
    _ = process([1, 2], [3, 4]) { BufferIO.writeStereo(left: $0, right: $1, frames: $2, to: planar.list.unsafeMutablePointer) }
    #expect(planar.samples(0) == [1, 2] && planar.samples(1) == [3, 4] && planar.samples(2) == [0, 0])

    let mono = TestBufferList([[9]], channels: 1)
    _ = process([1, 2], [3, 4]) { BufferIO.writeStereo(left: $0, right: $1, frames: $2, to: mono.list.unsafeMutablePointer) }
    #expect(mono.samples(0) == [2])
}
