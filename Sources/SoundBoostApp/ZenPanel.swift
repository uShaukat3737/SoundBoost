import SoundBoostCore
import SwiftUI

/// Zen mode: only the features the user picked, in their order.
struct ZenPanel: View {
    static let spacing: CGFloat = 10

    @Bindable var model: AppModel
    @State private var customizing = false
    /// Large cards start folded, except the volume boost.
    @State private var expanded: Set<ZenCard> = [.boost]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if customizing {
                    ZenEditor(model: model)
                } else {
                    VStack(alignment: .leading, spacing: Self.spacing) { cards }
                }
            }
            .modifier(ScreenFitScroll())
            HStack {
                Spacer()
                Button(customizing ? "Done" : "Customize…") { customizing.toggle() }
                    .keyboardShortcut(customizing ? .defaultAction : .none)
            }
        }
    }

    @ViewBuilder private var cards: some View {
        let layout = model.settings.zenLayout
        if layout.isEmpty {
            Text("Nothing here yet. Click Customize to add the features you use every day.")
                .font(.callout).foregroundStyle(.secondary)
        }
        ForEach(Array(ZenLayout.rows(layout).enumerated()), id: \.offset) { _, row in
            switch row {
            case .tiles(let cards):
                HStack(alignment: .top, spacing: Self.spacing) {
                    ForEach(cards, id: \.self) { ZenTile(card: $0, model: model) }
                    // A lone tile keeps half width so tiles line up.
                    if cards.count < ZenLayout.tilesPerRow { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
                }
            case .wide(let card):
                ZenSection(model: model, card: card, expanded: binding(for: card))
            }
        }
    }

    private func binding(for card: ZenCard) -> Binding<Bool> {
        Binding(get: { expanded.contains(card) },
                set: { isOn in if isOn { expanded.insert(card) } else { expanded.remove(card) } })
    }
}
