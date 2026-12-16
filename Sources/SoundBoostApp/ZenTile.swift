import SoundBoostCore
import SwiftUI

/// A half-width tile for a compact Zen card: title, on/off and one slider.
struct ZenTile: View {
    static let corner: CGFloat = 8

    let card: ZenCard
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: Self.corner).fill(.gray.opacity(0.1)))
            .zenAvailability(card, model: model)
    }

    @ViewBuilder private var content: some View {
        switch card {
        case .nightMode: effect(\.nightMode)
        case .ambience: effect(\.ambience)
        case .spatial: effect(\.spatial)
        case .width: effect(\.width)
        case .reverb: effect(\.reverb)
        case .delay: effect(\.delay)
        case .clarity: effect(\.clarity)
        case .multiband: effect(\.multiband)
        case .preamp:
            title(value: String(format: "%+.1f dB", model.settings.preampDB))
            Slider(value: $model.settings.preampDB, in: AudioSettings.preampRange).controlSize(.small)
        case .pitch:
            title(isOn: $model.settings.pitchEnabled)
            Slider(value: $model.settings.pitchSemitones, in: AudioSettings.pitchRange, step: 1)
                .controlSize(.small).disabled(!model.settings.pitchEnabled)
        case .balance:
            title(value: String(format: "%+.0f", model.settings.balance * 100))
            Slider(value: $model.settings.balance, in: AudioSettings.balanceRange).controlSize(.small)
        case .output:
            title()
            Picker("", selection: $model.settings.outputDeviceUID) {
                Text("System default").tag(String?.none)
                ForEach(model.devices) { Text($0.name).tag(Optional($0.uid)) }
            }
            .labelsHidden().controlSize(.small)
        default:
            ZenCardView(card: card, model: model)
        }
    }

    private func effect(_ keyPath: WritableKeyPath<AudioSettings, EffectSetting>) -> some View {
        let setting = Binding(get: { model.settings[keyPath: keyPath] }, set: { model.settings[keyPath: keyPath] = $0 })
        return Group {
            title(isOn: setting.enabled)
            Slider(value: setting.amount, in: 0...1).controlSize(.small).disabled(!setting.wrappedValue.enabled)
        }
    }

    /// Icon and name, then a value or an on/off switch on the right.
    private func title(value: String? = nil, isOn: Binding<Bool>? = nil) -> some View {
        HStack(spacing: 4) {
            Label(LocalizedStringKey(card.title), systemImage: card.icon).lineLimit(1).font(.callout)
            Spacer(minLength: 2)
            if let value { Text(value).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
            if let isOn { Toggle("", isOn: isOn).toggleStyle(.switch).controlSize(.mini).labelsHidden() }
        }
    }
}

/// A full-width Zen card that folds down to its title line.
struct ZenSection: View {
    @Bindable var model: AppModel
    let card: ZenCard
    @Binding var expanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { expanded.toggle() } label: {
                HStack {
                    Label(LocalizedStringKey(card.title), systemImage: card.icon).font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right").rotationEffect(.degrees(expanded ? 90 : 0)).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(expanded ? "Fold" : "Unfold")
            if expanded { ZenCardView(card: card, model: model) }
        }
    }
}

/// Scrolls its content once it's taller than the screen allows; otherwise sizes to fit.
struct ScreenFitScroll: ViewModifier {
    /// Room left for the menu bar, the panel's header and footer.
    static let reservedHeight: CGFloat = 230
    static let fallbackScreenHeight: CGFloat = 800

    @State private var contentHeight: CGFloat = 0

    func body(content: Content) -> some View {
        let screen = NSScreen.main?.visibleFrame.height ?? Self.fallbackScreenHeight
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .frame(height: min(contentHeight, screen - Self.reservedHeight))
    }
}

extension View {
    /// Greys out cards that need SoundBoost on while it's off.
    func zenAvailability(_ card: ZenCard, model: AppModel) -> some View {
        let active = model.settings.enabled || ZenCardView.worksWhileOff.contains(card)
        return disabled(!active).opacity(active ? 1 : 0.5)
    }
}
