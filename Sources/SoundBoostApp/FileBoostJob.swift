import AppKit
import Observation
import os
import SoundBoostCore
import Synchronization

/// Runs File Boost in the background, one file at a time, with progress and cancel.
@MainActor
@Observable
final class FileBoostJob {
    private static let log = Logger(subsystem: "local.soundboost", category: "fileboost")
    /// Only push progress to the UI in steps this big, not once per audio chunk.
    nonisolated static let progressStep = 0.01

    private(set) var isRunning = false
    private(set) var fileIndex = 0
    private(set) var fileCount = 0
    private(set) var progress = 0.0
    private(set) var message: String?
    private(set) var outputs: [URL] = []

    @ObservationIgnored private let cancelled = CancelFlag()

    func start(_ inputs: [URL], settings: AudioSettings) {
        guard !isRunning, !inputs.isEmpty else { return }
        isRunning = true
        cancelled.reset()
        fileCount = inputs.count
        outputs = []
        message = nil
        Task { await run(inputs, settings: settings) }
    }

    func cancel() { cancelled.set() }

    func revealOutputs() {
        NSWorkspace.shared.activateFileViewerSelecting(outputs)
    }

    private func run(_ inputs: [URL], settings: AudioSettings) async {
        var failures: [String] = []
        for (index, input) in inputs.enumerated() {
            fileIndex = index + 1
            progress = 0
            do {
                outputs.append(try await boost(input, settings: settings))
            } catch FileBooster.Error.cancelled {
                break
            } catch {
                Self.log.error("File boost failed for \(input.lastPathComponent, privacy: .public): \(String(describing: error), privacy: .public)")
                failures.append(input.lastPathComponent)
            }
        }
        isRunning = false
        message = summary(failures: failures)
    }

    private func boost(_ input: URL, settings: AudioSettings) async throws -> URL {
        let isVideo = VideoBooster.isVideo(input)
        let output = isVideo ? VideoBooster.outputURL(for: input)
            : FileBooster.outputURL(for: input, sampleRate: FileBooster.sampleRate(of: input) ?? 0)
        let flag = cancelled
        try await Task.detached(priority: .userInitiated) { [weak self] in
            var lastReported = -1.0
            let report: (Double) -> Bool = { fraction in
                if fraction - lastReported >= FileBoostJob.progressStep || fraction == 1 {
                    lastReported = fraction
                    Task { @MainActor in self?.progress = fraction }
                }
                return !flag.isSet
            }
            if isVideo {
                try await VideoBooster.boost(input, to: output, settings: settings, progress: report)
            } else {
                try FileBooster.boost(input, to: output, settings: settings, progress: report)
            }
        }.value
        return output
    }

    private func summary(failures: [String]) -> String {
        var parts: [String] = []
        if !outputs.isEmpty { parts.append(String(localized: "Boosted \(outputs.count) files, saved next to the originals.")) }
        if cancelled.isSet { parts.append(String(localized: "Cancelled.")) }
        if !failures.isEmpty { parts.append(String(localized: "Couldn't read: \(failures.joined(separator: ", ")).")) }
        return parts.joined(separator: " ")
    }
}

final class CancelFlag: Sendable {
    private let flag = Atomic<Bool>(false)
    var isSet: Bool { flag.load(ordering: .relaxed) }
    func set() { flag.store(true, ordering: .relaxed) }
    func reset() { flag.store(false, ordering: .relaxed) }
}
