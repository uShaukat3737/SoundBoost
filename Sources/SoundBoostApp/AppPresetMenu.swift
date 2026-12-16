import SoundBoostCore
import SwiftUI

/// Picks the EQ preset an app switches to while it plays.
struct AppPresetMenu: View {
    static let width: CGFloat = 90

    @Bindable var model: AppModel
    let app: AudioApp

    var body: some View {
        Menu {
            Button("No preset") { model.setPreset(nil, for: app) }
            Divider()
            ForEach(model.settings.allPresets.map(\.name), id: \.self) { name in
                Button(LocalizedStringKey(name)) { model.setPreset(name, for: app) }
            }
        } label: {
            Text(model.preset(for: app).map { LocalizedStringKey($0) } ?? "EQ").lineLimit(1)
        }
        .menuStyle(.borderlessButton)
        .frame(width: Self.width)
        .disabled(!model.settings.autoSwitchEQ)
        .help("EQ preset to use while this app is playing")
    }
}
