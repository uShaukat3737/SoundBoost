import SoundBoostCore
import SwiftUI

struct SoundTab: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BoostSection(boostDB: $model.settings.boostDB, headroomDB: { model.engine.headroomDB })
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
    static let refreshSeconds: TimeInterval = 0.25

    @Binding var boostDB: Float
    /// The limiter's live headroom, for the "limited above" marker.
    var headroomDB: () -> Float? = { nil }

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.refreshSeconds)) { _ in
            let limit = Limiter.limitPoint(boostDB: boostDB, headroomDB: headroomDB(), in: AudioSettings.boostRange)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    SectionTitle(text: "Volume boost")
                    Spacer()
                    Text(String(format: "+%.1f dB", boostDB)).monospacedDigit().foregroundStyle(.secondary)
                }
                HStack {
                    Image(systemName: "speaker.fill")
                    Slider(value: $boostDB, in: AudioSettings.boostRange)
                        .overlay { LimitMarker(limitDB: limit) }
                    Image(systemName: "speaker.wave.3.fill")
                }
                if let limit {
                    Text(String(format: String(localized: "Sound is limited above +%.1f dB"), limit))
                        .font(.caption).foregroundStyle(.orange)
                }
            }
        }
    }
}

/// A line on the boost slider where what's playing starts being limited. Just an indicator: boosting
/// past it is fine, the limiter catches the peaks.
struct LimitMarker: View {
    static let knobInset: CGFloat = 10      // the slider track starts and ends half a knob in
    static let size = CGSize(width: 2, height: 18)

    let limitDB: Float?

    var body: some View {
        GeometryReader { geometry in
            if let limitDB {
                let range = AudioSettings.boostRange
                let fraction = CGFloat((limitDB - range.lowerBound) / (range.upperBound - range.lowerBound))
                let x = Self.knobInset + fraction * (geometry.size.width - 2 * Self.knobInset)
                Capsule().fill(.orange)
                    .frame(width: Self.size.width, height: Self.size.height)
                    .position(x: x, y: geometry.size.height / 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
