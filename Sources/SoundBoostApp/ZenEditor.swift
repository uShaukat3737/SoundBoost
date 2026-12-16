import SoundBoostCore
import SwiftUI

/// Drag features in, reorder them, drag them back out. The context menu, keyboard and VoiceOver do the same.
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
            Button { remove(card) } label: { Label("Remove from Zen", systemImage: "minus.circle.fill").labelStyle(.iconOnly) }
                .buttonStyle(.borderless)
                .help("Remove from Zen")
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: Self.rowCorner)
            .fill(target == card ? AnyShapeStyle(Color.accentColor.opacity(0.2)) : AnyShapeStyle(.quaternary)))
        .contextMenu {
            Button("Move Up") { move(card, by: -1) }
            Button("Move Down") { move(card, by: 1) }
            Button("Remove from Zen") { remove(card) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Move Up") { move(card, by: -1) }
        .accessibilityAction(named: "Move Down") { move(card, by: 1) }
        .accessibilityAction(named: "Remove from Zen") { remove(card) }
        .draggable(card.rawValue)
        .dropDestination(for: String.self) { items, _ in drop(items) { insert($0, before: card) } } isTargeted: { over in
            target = over ? card : (target == card ? nil : target)
        }
    }

    /// Dropping below the last row adds to the end.
    private var endZone: some View {
        Text("Drop here to add at the end").font(.caption).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(RoundedRectangle(cornerRadius: Self.rowCorner).strokeBorder(.tertiary, style: StrokeStyle(dash: [4])))
            .dropDestination(for: String.self) { items, _ in drop(items) { insert($0, before: nil) } }
    }

    private func chip(_ card: ZenCard) -> some View {
        // Not a Button: on macOS a button swallows the drag gesture.
        Label(LocalizedStringKey(card.title), systemImage: card.icon)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: Self.rowCorner).fill(.quaternary))
            .contentShape(Rectangle())
            .onTapGesture { insert(card, before: nil) }
            .focusable()
            .onKeyPress(keys: [.space, .return]) { _ in
                insert(card, before: nil)
                return .handled
            }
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

    private func move(_ card: ZenCard, by offset: Int) {
        model.settings.zenLayout = ZenLayout.moving(card, by: offset, in: model.settings.zenLayout)
    }

    private func remove(_ card: ZenCard) {
        model.settings.zenLayout = ZenLayout.removing(card, from: model.settings.zenLayout)
    }
}
