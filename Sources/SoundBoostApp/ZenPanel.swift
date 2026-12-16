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

/// Drag features in, reorder them, drag them back out. Buttons do the same for keyboard users.
struct ZenEditor: View {
    static let rowCorner: CGFloat = 6
    static let chipMinWidth: CGFloat = 120

    @Bindable var model: AppModel
    @State private var target: ZenCard?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Your features")
            Text("Drag to reorder. Drag features here from below to add them.").font(.caption).foregroundStyle(.secondary)
            VStack(spacing: 4) {
                ForEach(model.settings.zenLayout, id: \.self, content: row)
                endZone
            }
            Divider()
            SectionTitle(text: "More features")
            Text("Drag a feature back here, or click −, to remove it.").font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.chipMinWidth))], alignment: .leading) {
                ForEach(ZenLayout.available(excluding: model.settings.zenLayout), id: \.self, content: chip)
            }
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .topLeading)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { items, _ in drop(items) { remove($0) } }
        }
    }

    private func row(_ card: ZenCard) -> some View {
        HStack {
            Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
            Label(LocalizedStringKey(card.title), systemImage: card.icon)
            Spacer()
            Button { remove(card) } label: { Image(systemName: "minus.circle.fill") }
                .buttonStyle(.borderless)
                .help("Remove from Zen")
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: Self.rowCorner).fill(target == card ? .blue.opacity(0.2) : .gray.opacity(0.12)))
        .draggable(card.rawValue)
        .dropDestination(for: String.self) { items, _ in drop(items) { insert($0, before: card) } } isTargeted: { over in
            target = over ? card : (target == card ? nil : target)
        }
    }

    /// Dropping below the last row adds to the end.
    private var endZone: some View {
        Text("Drop here to add at the end").font(.caption).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(RoundedRectangle(cornerRadius: Self.rowCorner).strokeBorder(.gray.opacity(0.4), style: StrokeStyle(dash: [4])))
            .dropDestination(for: String.self) { items, _ in drop(items) { insert($0, before: nil) } }
    }

    private func chip(_ card: ZenCard) -> some View {
        // Not a Button: on macOS a button swallows the drag gesture.
        Label(LocalizedStringKey(card.title), systemImage: card.icon)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: Self.rowCorner).fill(.gray.opacity(0.12)))
            .contentShape(Rectangle())
            .onTapGesture { insert(card, before: nil) }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { insert(card, before: nil) }
            .help("Click or drag to add")
            .draggable(card.rawValue)
    }

    /// Dragged items are plain strings; anything that isn't a card name is ignored.
    private func drop(_ items: [String], _ action: (ZenCard) -> Void) -> Bool {
        let cards = items.compactMap(ZenCard.init(rawValue:))
        cards.forEach(action)
        target = nil
        return !cards.isEmpty
    }

    private func insert(_ card: ZenCard, before other: ZenCard?) {
        model.settings.zenLayout = ZenLayout.inserting(card, before: other, into: model.settings.zenLayout)
    }

    private func remove(_ card: ZenCard) {
        model.settings.zenLayout = ZenLayout.removing(card, from: model.settings.zenLayout)
    }
}
