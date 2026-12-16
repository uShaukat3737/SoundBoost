import SoundBoostCore
import SwiftUI

struct SettingsTab: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "General")
            Toggle("Start SoundBoost at login", isOn: $model.startsAtLogin)
            Toggle("Sleep when idle (pause effects after 30 s of silence)", isOn: $model.settings.sleepWhenIdle)
            Toggle("Allow virtual and aggregate outputs (not recommended)", isOn: $model.settings.allowUnsupportedOutput)
            Divider()
            HotKeySettings(model: model)
            Divider()
            HStack {
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Uninstall SoundBoost…", role: .destructive) { model.uninstall() }
            }
        }
    }
}

private struct HotKeySettings: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: $model.settings.hotkeysEnabled) { SectionTitle(text: "Hotkeys") }
            Group {
                ForEach(HotKeyAction.allCases, id: \.self) { action in
                    HStack {
                        Text(LocalizedStringKey(action.title))
                        Spacer()
                        HotKeyRecorder(model: model, action: action)
                    }
                    .font(.callout)
                }
                if !model.hotKeyConflicts.isEmpty {
                    Text("Shortcuts marked ⚠︎ are already used by another app.").font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Show on-screen overlay", isOn: $model.settings.showOverlay)
                Toggle("Play a sound when a hotkey is used", isOn: $model.settings.playFeedback)
            }
            .disabled(!model.settings.hotkeysEnabled)
        }
    }
}
