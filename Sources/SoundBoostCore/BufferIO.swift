import CoreAudio

/// Moves Float32 audio between Core Audio buffer lists (any layout) and two
/// planar L/R scratch buffers. Allocation-free; safe on the real-time thread.
/// Short or missing buffers never read or write out of bounds: missing input is silence.
public enum BufferIO {
    public static func readStereo(from list: UnsafePointer<AudioBufferList>, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        left.update(repeating: 0, count: frames)
        right.update(repeating: 0, count: frames)
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        guard let first = buffers.first else { return }

        if isPlanar(buffers) {
            copy(from: buffers[0], channel: 0, to: left, frames: frames)
            copy(from: buffers[1], channel: 0, to: right, frames: frames)
            return
        }
        let rightChannel = first.mNumberChannels >= 2 ? 1 : 0
        copy(from: first, channel: 0, to: left, frames: frames)
        copy(from: first, channel: rightChannel, to: right, frames: frames)
    }

    /// Writes L/R into the first two channels, silences any others, and folds to mono for 1-channel outputs.
    public static func writeStereo(left: UnsafePointer<Float>, right: UnsafePointer<Float>, frames: Int, to list: UnsafeMutablePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(list)
        for buffer in buffers {
            buffer.mData?.initializeMemory(as: UInt8.self, repeating: 0, count: Int(buffer.mDataByteSize))
        }
        guard let first = buffers.first, let dst = first.mData?.assumingMemoryBound(to: Float.self) else { return }

        if isPlanar(buffers) {
            write(left, to: buffers[0], frames: frames)
            write(right, to: buffers[1], frames: frames)
            return
        }
        let channels = Int(first.mNumberChannels)
        let n = min(frames, capacity(of: first))
        for i in 0..<n {
            if channels >= 2 {
                dst[i * channels] = left[i]
                dst[i * channels + 1] = right[i]
            } else {
                dst[i] = (left[i] + right[i]) * 0.5
            }
        }
    }

    private static func write(_ src: UnsafePointer<Float>, to buffer: AudioBuffer, frames: Int) {
        guard let dst = buffer.mData?.assumingMemoryBound(to: Float.self) else { return }
        dst.update(from: src, count: min(frames, capacity(of: buffer)))
    }

    static func isPlanar(_ buffers: UnsafeMutableAudioBufferListPointer) -> Bool {
        buffers.count >= 2 && buffers[0].mNumberChannels == 1
    }

    /// Frames a buffer can hold for its channel count.
    static func capacity(of buffer: AudioBuffer) -> Int {
        Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / max(1, Int(buffer.mNumberChannels))
    }

    private static func copy(from buffer: AudioBuffer, channel: Int, to dst: UnsafeMutablePointer<Float>, frames: Int) {
        guard let src = buffer.mData?.assumingMemoryBound(to: Float.self) else { return }
        let stride = max(1, Int(buffer.mNumberChannels))
        for i in 0..<min(frames, capacity(of: buffer)) {
            dst[i] = src[i * stride + channel]
        }
    }
}
