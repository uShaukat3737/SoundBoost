import AppKit
import SoundBoostCore
import SwiftUI

enum PanelTab: String, CaseIterable, Identifiable {
    case sound = "Sound", effects = "Effects", apps = "Apps", tools = "Tools", settings = "Settings"
    var id: String { rawValue }
}

struct MainPanel: View {
    static let width: CGFloat = 420
    static let headerIconSize: CGFloat = 30

    @Bindable var model: AppModel
    @State private var tab = PanelTab.sound

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            StatusBanner(model: model)
            if model.settings.zenMode {
                ZenPanel(model: model)
            } else {
                Picker("", selection: $tab) {
                    ForEach(PanelTab.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                content.modifier(ScreenFitScroll())
            }
            Divider()
            HStack {
                Text("Original audio is muted while SoundBoost is on.").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: Self.width)
        .touchBar { TouchBarControls(model: model) }
    }

    @ViewBuilder private var content: some View {
        switch tab {
        case .sound: SoundTab(model: model)
        case .effects: EffectsSection(model: model).disabled(!model.settings.enabled)
        case .apps: AppsTab(model: model).disabled(!model.settings.enabled)
        case .tools: ToolsTab(model: model)
        case .settings: SettingsTab(model: model)
        }
    }

    private var header: some View {
        HStack {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: Self.headerIconSize, height: Self.headerIconSize)
            Text("SoundBoost").font(.title2.bold())
            Spacer()
            Picker("", selection: $model.settings.zenMode) {
                Text("Zen").tag(true)
                Text("Advanced").tag(false)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .help("Zen shows only the features you pick; Advanced shows everything")
            ProfileMenu(model: model)
            Toggle("On", isOn: $model.settings.enabled).toggleStyle(.switch).labelsHidden()
        }
    }
}

/// Engine state and the last action's notice, with a fix-it button where there is one.
struct StatusBanner: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch model.status {
            case .pausedForAirPlay:
                Label("Paused while AirPlay is in use. SoundBoost resumes when you switch back.", systemImage: "airplayaudio")
            case .unsupportedOutput:
                HStack {
                    Label("This output is a virtual or aggregate device and may not work.", systemImage: "exclamationmark.triangle")
                    Button("Use anyway") { model.settings.allowUnsupportedOutput = true }.controlSize(.small)
                }
            case .failed(let reason):
                Label("Couldn't start audio processing (\(reason)). Normal audio is unaffected.", systemImage: "xmark.octagon")
                    .foregroundStyle(.red)
            case .off, .running:
                EmptyView()
            }
            if let notice = model.notice {
                HStack {
                    Text(notice)
                    Spacer()
                    Button("Dismiss") { model.notice = nil }.controlSize(.small).buttonStyle(.borderless)
                }
            }
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct TouchBarControls: View {
    @Bindable var model: AppModel

    var body: some View {
        Toggle("SoundBoost", isOn: $model.settings.enabled)
        Slider(value: $model.settings.boostDB, in: AudioSettings.boostRange).frame(width: 200)
        Toggle("EQ", isOn: $model.settings.eqEnabled)
        Button(model.settings.presetName) { model.perform(.nextPreset) }
    }
}

struct SectionTitle: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text).font(.headline)
    }
}
