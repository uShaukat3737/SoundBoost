import CoreAudio
import Foundation

/// The muting taps one engine run uses: a global tap for everything except us and the
/// separately-tapped apps, then one tap per app (in `AppTap` order) so each gets its own gain.
struct ProcessTaps {
    private(set) var ids: [AudioObjectID] = []
    private(set) var uids: [String] = []

    mutating func create(excludingSelf me: AudioObjectID, apps: [AppTap]) throws {
        let separate = apps.flatMap(\.processes)
        try add(CATapDescription(stereoGlobalTapButExcludeProcesses: [me] + separate), name: "SoundBoost tap")
        for app in apps {
            try add(CATapDescription(stereoMixdownOfProcesses: app.processes), name: "SoundBoost \(app.appID)")
        }
    }

    mutating func destroy() {
        ids.forEach { AudioHardwareDestroyProcessTap($0) }
        ids = []
        uids = []
    }

    private mutating func add(_ description: CATapDescription, name: String) throws {
        description.uuid = UUID()
        description.name = name
        description.isPrivate = true
        description.muteBehavior = .mutedWhenTapped
        var id = AudioObjectID(kAudioObjectUnknown)
        let status = AudioHardwareCreateProcessTap(description, &id)
        guard status == noErr else { throw SystemAudioError.tapFailed(status) }
        ids.append(id)
        uids.append(description.uuid.uuidString)
    }
}
