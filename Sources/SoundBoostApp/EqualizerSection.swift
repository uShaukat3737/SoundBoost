import SoundBoostCore
import SwiftUI

struct EqualizerSection: View {
    static let sliderHeight: CGFloat = 110
    static let bandWidth: CGFloat = 30
    static let narrowBandWidth: CGFloat = 11
    /// In 31-band mode only every sixth frequency is labelled, so labels stay readable (tooltips name the rest).
    static let narrowLabelEvery = 6

    @Bindable var model: AppModel
    @State private var newPresetName: String?
    @State private var confirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(isOn: $model.settings.eqEnabled) { SectionTitle(text: "Equalizer") }
                Spacer()
                Picker("Bands", selection: $model.settings.eqMode) {
                    Text(verbatim: "10").tag(EQMode.ten)
                    Text(verbatim: "31").tag(EQMode.thirtyOne)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                .help("Switch between the 10-band and the 31-band equalizer")
                presetMenu
            }
            if newPresetName != nil { namingRow }
            HStack(spacing: isNarrow ? 1.5 : 4) {
                ForEach(frequencies.indices, id: \.self) { band in
                    BandSlider(band: band, frequency: frequencies[band], narrow: isNarrow, model: model)
                }
            }
            .disabled(!model.settings.eqEnabled)
        }
        .confirmationDialog("Delete preset \"\(model.settings.presetName)\"?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) { model.deleteSelectedPreset() }
        }
    }

    private var isNarrow: Bool { model.settings.eqMode == .thirtyOne }
    private var frequencies: [Float] { isNarrow ? AudioSettings.bandFrequencies31 : AudioSettings.bandFrequencies }

    private var presetMenu: some View {
        Menu(model.settings.presetName) {
            ForEach(EQPreset.all) { preset in
                Button(preset.name) { model.selectPreset(named: preset.name) }
            }
            if !model.settings.customPresets.isEmpty {
                Divider()
                ForEach(model.settings.customPresets) { preset in
                    Button(preset.name) { model.selectPreset(named: preset.name) }
                }
            }
            Divider()
            Button("Save current as preset…") { newPresetName = "" }
            if model.isCustomPresetSelected {
                Button("Delete \"\(model.settings.presetName)\"", role: .destructive) { confirmingDelete = true }
            }
        }
        .fixedSize()
    }

    private var namingRow: some View {
        HStack {
            TextField("Preset name", text: Binding(get: { newPresetName ?? "" }, set: { newPresetName = $0 }))
                .textFieldStyle(.roundedBorder)
                .onSubmit(save)
            Button("Save", action: save).keyboardShortcut(.defaultAction)
            Button("Cancel") { newPresetName = nil }
        }
    }

    private func save() {
        model.saveCurrentPreset(as: newPresetName ?? "")
        if model.notice == nil { newPresetName = nil }
    }
}

private struct BandSlider: View {
    let band: Int
    let frequency: Float
    let narrow: Bool
    let model: AppModel

    var body: some View {
        VStack(spacing: 4) {
            if !narrow {
                Text(String(format: "%+.0f", gain.wrappedValue)).font(.caption2).monospacedDigit()
            }
            Slider(value: gain, in: AudioSettings.eqGainRange)
                .controlSize(narrow ? .mini : .regular)
                .frame(width: EqualizerSection.sliderHeight)
                .rotationEffect(.degrees(-90))
                .frame(width: width, height: EqualizerSection.sliderHeight)
            Text(showLabel ? label : " ").font(.caption2)
                .foregroundStyle(.secondary).fixedSize()
        }
        .frame(width: width)
        .help(String(format: "%@ Hz: %+.1f dB", label, gain.wrappedValue))
    }

    private var width: CGFloat { narrow ? EqualizerSection.narrowBandWidth : EqualizerSection.bandWidth }
    private var showLabel: Bool { !narrow || band % EqualizerSection.narrowLabelEvery == 0 }

    private var gain: Binding<Float> {
        Binding(
            get: { narrow ? model.settings.eqGains31[band] : model.settings.eqGains[band] },
            set: { narrow ? model.setBand31(band, gain: $0) : model.setBand(band, gain: $0) }
        )
    }

    private var label: String {
        frequency >= 1_000 ? String(format: frequency.truncatingRemainder(dividingBy: 1_000) == 0 ? "%.0fk" : "%.1fk", frequency / 1_000)
            : String(format: "%.0f", frequency)
    }
}
