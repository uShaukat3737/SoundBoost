import SoundBoostCore
import SwiftUI

struct SoundTab: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BoostSection(boostDB: $model.settings.boostDB)
            PreampRow(preampDB: $model.settings.preampDB)
            Divider()
            EqualizerSection(model: model)
            Divider()
            HeadphoneSection(model: model)
            Divider()
            OutputSection(model: model)
        }
        .disabled(!model.settings.enabled)
        .opacity(model.settings.enabled ? 1 : 0.5)
    }
}

struct BoostSection: View {
    @Binding var boostDB: Float

    /// The slider moves in VLC-style percent; the setting stays in dB.
    private var percent: Binding<Float> {
        Binding(get: { AudioSettings.boostPercent(db: boostDB) },
                set: { boostDB = AudioSettings.boostDB(percent: $0) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionTitle(text: "Volume boost")
                Spacer()
                Text(verbatim: "\(Int(percent.wrappedValue.rounded()))%").monospacedDigit().foregroundStyle(.secondary)
            }
            HStack {
                Image(systemName: "speaker.fill")
                Slider(value: percent, in: AudioSettings.boostPercentRange)
                Image(systemName: "speaker.wave.3.fill")
            }
        }
    }
}

/// Gain before the EQ: lower it to make room for big EQ boosts.
struct PreampRow: View {
    static let labelWidth: CGFloat = 64

    @Binding var preampDB: Float

    var body: some View {
        HStack {
            Text("Preamp").frame(width: Self.labelWidth, alignment: .leading)
            Slider(value: $preampDB, in: AudioSettings.preampRange)
            Text(String(format: "%+.1f dB", preampDB)).font(.caption).monospacedDigit()
            Button("Reset") { preampDB = 0 }.controlSize(.small).disabled(preampDB == 0)
        }
    }
}

struct OutputSection: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(selection: $model.settings.outputDeviceUID) {
                Text("System default").tag(String?.none)
                ForEach(model.devices) { device in
                    Text(device.name).tag(Optional(device.uid))
                }
            } label: {
                SectionTitle(text: "Output")
            }
            if model.availableSampleRates.count > 1 {
                Picker(selection: sampleRate) {
                    ForEach(model.availableSampleRates, id: \.self) { rate in
                        Text(String(format: "%.1f kHz", rate / 1_000)).tag(rate)
                    }
                } label: {
                    Text("Sample rate")
                }
            }
        }
    }

    private var sampleRate: Binding<Double> {
        Binding(get: { model.currentSampleRate ?? 0 }, set: { model.setSampleRate($0) })
    }
}
