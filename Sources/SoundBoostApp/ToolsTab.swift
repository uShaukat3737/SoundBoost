import SoundBoostCore
import SwiftUI

struct ToolsTab: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProfilesSection(model: model)
            Divider()
            FileBoostSection(job: model.fileBoost, choose: model.chooseFilesToBoost)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(text: "EQ presets")
                Text("\(model.settings.customPresets.count) custom presets").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("Import…") { model.importPresets() }
                    Button("Export…") { model.exportPresets() }.disabled(model.settings.customPresets.isEmpty)
                }
            }
        }
    }
}

/// File Boost: render audio and video files through the current settings into new files.
struct FileBoostSection: View {
    let job: FileBoostJob
    let choose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(text: "File Boost")
            Text("Apply your current boost, EQ and effects to audio or video files. Originals are kept; results are saved next to them.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if job.isRunning {
                HStack {
                    ProgressView(value: job.progress)
                    Text(verbatim: "\(job.fileIndex)/\(job.fileCount)").font(.caption).monospacedDigit()
                    Button("Cancel") { job.cancel() }.controlSize(.small)
                }
            } else {
                Button("Choose files…", action: choose)
            }
            if let message = job.message, !message.isEmpty {
                HStack {
                    Text(message).font(.caption)
                    if !job.outputs.isEmpty { Button("Show in Finder") { job.revealOutputs() }.controlSize(.small) }
                }
            }
        }
    }
}
