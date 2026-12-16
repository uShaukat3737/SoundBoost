import SoundBoostCore
import SwiftUI

/// 3D Surround: virtual 5.0 speakers rendered for headphones or speakers.
struct SurroundSection: View {
    static let labelWidth: CGFloat = 70

    @Binding var surround: SurroundSettings
    @State private var showSpeakers = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle(isOn: $surround.enabled) {
                    Label("3D Surround", systemImage: "dot.radiowaves.left.and.right").font(.headline)
                }
                Spacer()
                Picker("", selection: $surround.speakerType) {
                    ForEach(SpeakerType.allCases, id: \.self) { Text(LocalizedStringKey($0.title)).tag($0) }
                }
                .labelsHidden().fixedSize()
            }
            Group {
                LabeledSlider(title: "Intensity", value: $surround.intensity, range: 0...1)
                LabeledSlider(title: "Bass", value: $surround.bass, range: 0...1)
                DisclosureGroup("Speaker levels", isExpanded: $showSpeakers) {
                    ForEach(VirtualSpeaker.allCases, id: \.self) { speaker in
                        LabeledSlider(title: LocalizedStringKey(speaker.title), value: gain(speaker),
                                      range: SurroundSettings.speakerGainRange, unit: "dB")
                    }
                }
                .font(.callout)
            }
            .disabled(!surround.enabled)
            .opacity(surround.enabled ? 1 : 0.5)
        }
    }

    private func gain(_ speaker: VirtualSpeaker) -> Binding<Float> {
        Binding(get: { surround.speakerGains[speaker.rawValue] },
                set: { surround.speakerGains[speaker.rawValue] = $0 })
    }
}

struct LabeledSlider: View {
    let title: LocalizedStringKey
    @Binding var value: Float
    let range: ClosedRange<Float>
    var unit: String?

    var body: some View {
        HStack {
            Text(title).frame(width: SurroundSection.labelWidth + 30, alignment: .leading)
            Slider(value: $value, in: range)
            if let unit {
                Text(String(format: "%+.0f %@", value, unit)).font(.caption).monospacedDigit().frame(width: 44)
            }
        }
    }
}
