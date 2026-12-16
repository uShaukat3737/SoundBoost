import SoundBoostCore
import SwiftUI

struct EffectsSection: View {
    static let titleWidth: CGFloat = 120

    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(text: "Effects")
                Spacer()
                Button("Reset") { model.resetEffects() }.controlSize(.small)
            }
            SurroundSection(surround: $model.settings.surround)
            Divider()
            EffectRow(title: "Night Mode", icon: "moon.fill", setting: $model.settings.nightMode)
            EffectRow(title: "Ambience", icon: "music.note.house.fill", setting: $model.settings.ambience)
            EffectRow(title: "Spatial", icon: "dot.radiowaves.left.and.right", setting: $model.settings.spatial)
            EffectRow(title: "Width", icon: "arrow.left.and.right", setting: $model.settings.width)
            EffectRow(title: "Reverb", icon: "waveform.path", setting: $model.settings.reverb)
            EffectRow(title: "Delay", icon: "repeat", setting: $model.settings.delay)
            EffectRow(title: "Clarity", icon: "sparkles", setting: $model.settings.clarity)
            EffectRow(title: "Multiband", icon: "chart.bar.fill", setting: $model.settings.multiband)
            PitchRow(enabled: $model.settings.pitchEnabled, semitones: $model.settings.pitchSemitones)
            BalanceRow(balance: $model.settings.balance)
            Toggle(isOn: $model.settings.phaseInvert) {
                Label("Phase invert (right channel)", systemImage: "waveform.path.badge.minus")
            }
        }
    }
}

struct EffectRow: View {
    let title: LocalizedStringKey
    let icon: String
    @Binding var setting: EffectSetting

    var body: some View {
        HStack {
            Toggle(isOn: $setting.enabled) { Label(title, systemImage: icon) }
                .frame(width: EffectsSection.titleWidth, alignment: .leading)
            Slider(value: $setting.amount, in: 0...1).disabled(!setting.enabled)
        }
    }
}

struct PitchRow: View {
    @Binding var enabled: Bool
    @Binding var semitones: Float

    var body: some View {
        HStack {
            Toggle(isOn: $enabled) { Label("Pitch", systemImage: "tuningfork") }
                .frame(width: EffectsSection.titleWidth, alignment: .leading)
            Slider(value: $semitones, in: AudioSettings.pitchRange, step: 1).disabled(!enabled)
            Text(String(format: "%+.0f st", semitones)).font(.caption).monospacedDigit().frame(width: 40)
        }
    }
}

struct BalanceRow: View {
    @Binding var balance: Float

    var body: some View {
        HStack {
            Label("Balance", systemImage: "slider.horizontal.below.rectangle")
                .frame(width: EffectsSection.titleWidth, alignment: .leading)
            Text("L").font(.caption)
            Slider(value: $balance, in: AudioSettings.balanceRange)
            Text("R").font(.caption)
            Button("Centre") { balance = 0 }.controlSize(.small).disabled(balance == 0)
        }
    }
}
