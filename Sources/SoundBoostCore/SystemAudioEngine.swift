import CoreAudio
import Foundation
import os

public enum SystemAudioError: Error, Equatable {
    case noOutputDevice
    case ownProcessUnknown
    case tapFailed(OSStatus)
    case aggregateFailed(OSStatus)
    case unsupportedFormat
    case ioProcFailed(OSStatus)
    case startFailed(OSStatus)
    case chainFailed
}

/// Captures all system audio (except our own) through a muting process tap, runs it
/// through an `EffectChain`, and plays the result on one output device.
/// Not thread-safe: call start/stop/apply from the main thread.
public final class SystemAudioEngine: @unchecked Sendable {
    private static let log = Logger(subsystem: "local.soundboost", category: "engine")
    static let scratchFrames = 16_384

    private var taps = ProcessTaps()
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var context: RenderContext?
    public private(set) var activeOutputUID: String?
    /// The apps currently tapped separately for per-app volume.
    public private(set) var appTaps: [AppTap] = []

    public init() {}

    deinit { stop() }

    public var isRunning: Bool { procID != nil }

    /// The limiter's headroom for what's playing (see `Limiter.headroomDB`); nil when stopped or asleep.
    public var headroomDB: Float? {
        guard let context, !context.isSleeping else { return nil }
        return context.chain.limiter.headroomDB
    }

    /// Starts processing into `outputUID`, or the system default output when nil or missing.
    public func start(outputUID: String?, settings: AudioSettings, appTaps: [AppTap] = []) throws {
        stop()
        do {
            try startPipeline(outputUID: outputUID, settings: settings, appTaps: appTaps)
        } catch {
            stop()
            throw error
        }
    }

    public func apply(_ settings: AudioSettings) {
        context?.chain.apply(settings)
        for (tap, gain) in zip(appTaps, context?.appGains ?? []) { gain.store(settings.appVolumes[tap.appID] ?? 1) }
    }

    /// Tears everything down; the OS restores normal audio as soon as the tap is destroyed.
    public func stop() {
        if let procID {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
        }
        procID = nil
        if aggregateID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(aggregateID) }
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        taps.destroy()
        appTaps = []
        context = nil
        activeOutputUID = nil
    }

    private func startPipeline(outputUID: String?, settings: AudioSettings, appTaps: [AppTap]) throws {
        let uid = try Self.resolveOutput(outputUID)
        guard let me = Self.ownProcessObject() else { throw SystemAudioError.ownProcessUnknown }
        try taps.create(excludingSelf: me, apps: appTaps)
        try createAggregate(outputUID: uid, tapUIDs: taps.uids)
        try Self.requireFloat32(aggregateID)

        let sampleRate: Float64 = CoreAudioProperty.value(aggregateID, kAudioDevicePropertyNominalSampleRate) ?? 48_000
        let bufferFrames: UInt32 = CoreAudioProperty.value(aggregateID, kAudioDevicePropertyBufferFrameSize) ?? 512
        guard let chain = try? EffectChain(sampleRate: sampleRate, maxFrames: Int(max(bufferFrames, 512))) else {
            throw SystemAudioError.chainFailed
        }
        chain.apply(settings)
        let context = RenderContext(chain: chain, capacity: Self.scratchFrames, appGains: appTaps.map { AtomicFloat($0.gain) })
        self.context = context
        self.appTaps = appTaps

        var newProc: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcIDWithBlock(&newProc, aggregateID, nil) { _, input, _, output, _ in
            context.render(input: input, output: output)
        }
        guard status == noErr, let newProc else { throw SystemAudioError.ioProcFailed(status) }
        procID = newProc
        let started = AudioDeviceStart(aggregateID, newProc)
        guard started == noErr else { throw SystemAudioError.startFailed(started) }
        activeOutputUID = uid
        Self.log.info("Started: \(sampleRate) Hz, \(bufferFrames) frames, output \(uid, privacy: .public), \(appTaps.count) app taps")
    }

    public static func resolveOutput(_ requested: String?) throws -> String {
        if let requested, OutputDevices.deviceID(forUID: requested) != nil { return requested }
        guard let fallback = OutputDevices.defaultOutputUID() else { throw SystemAudioError.noOutputDevice }
        return fallback
    }

    private func createAggregate(outputUID: String, tapUIDs: [String]) throws {
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "SoundBoost",
            kAudioAggregateDeviceUIDKey: "local.soundboost.aggregate.\(UUID().uuidString)",
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: tapUIDs.map { [kAudioSubTapUIDKey: $0, kAudioSubTapDriftCompensationKey: true] },
        ]
        let status = AudioHardwareCreateAggregateDevice(description as CFDictionary, &aggregateID)
        guard status == noErr else { throw SystemAudioError.aggregateFailed(status) }
    }

    static func ownProcessObject() -> AudioObjectID? {
        var pid = getpid()
        var address = CoreAudioProperty.address(kAudioHardwarePropertyTranslatePIDToProcessObject)
        var object = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                                UInt32(MemoryLayout<pid_t>.size), &pid, &size, &object)
        return status == noErr && object != kAudioObjectUnknown ? object : nil
    }

    /// BufferIO handles Float32 only; refuse anything else rather than play noise.
    static func requireFloat32(_ device: AudioObjectID) throws {
        for scope in [kAudioObjectPropertyScopeInput, kAudioObjectPropertyScopeOutput] {
            var address = CoreAudioProperty.address(kAudioDevicePropertyStreamFormat, scope: scope)
            var format = AudioStreamBasicDescription()
            var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
            guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &format) == noErr else { continue }
            let isFloat = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
            guard isFloat, format.mBitsPerChannel == 32 else { throw SystemAudioError.unsupportedFormat }
        }
    }
}
