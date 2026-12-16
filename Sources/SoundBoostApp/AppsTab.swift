import SoundBoostCore
import SwiftUI

/// Per-app volume: one slider for each app that is using audio.
struct AppsTab: View {
    static let iconSize: CGFloat = 20
    static let nameWidth: CGFloat = 110
    static let percentWidth: CGFloat = 42

    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(text: "App volume")
                Spacer()
                Button("Reset") { model.settings.appVolumes = [:] }
                    .controlSize(.small).disabled(model.settings.appVolumes.isEmpty)
            }
            Toggle("Switch EQ preset with the playing app", isOn: $model.settings.autoSwitchEQ)
            if model.audioApps.isEmpty {
                Text("No apps are using audio right now.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(model.audioApps) { app in
                HStack {
                    if let icon = app.icon {
                        Image(nsImage: icon).resizable().frame(width: Self.iconSize, height: Self.iconSize)
                    }
                    Text(app.name).lineLimit(1).frame(width: Self.nameWidth, alignment: .leading)
                    Slider(value: volume(app), in: AudioSettings.appVolumeRange)
                    Text(String(format: "%.0f%%", model.volume(for: app) * 100))
                        .font(.caption).monospacedDigit().frame(width: Self.percentWidth, alignment: .trailing)
                    AppPresetMenu(model: model, app: app)
                }
                .contextMenu { Button("Reset volume") { model.setVolume(1, for: app) } }
            }
        }
    }

    private func volume(_ app: AudioApp) -> Binding<Float> {
        Binding(get: { model.volume(for: app) }, set: { model.setVolume($0, for: app) })
    }
}
