/// A feature that can be placed on the Zen page.
public enum ZenCard: String, CaseIterable, Sendable {
    case boost, preamp, equalizer, headphones, output, surround
    case nightMode, ambience, spatial, width, reverb, delay, clarity, multiband, pitch, balance
    case appVolume, profiles, fileBoost

    public var title: String {
        switch self {
        case .boost: return "Volume boost"
        case .preamp: return "Preamp"
        case .equalizer: return "Equalizer"
        case .headphones: return "Headphone EQ"
        case .output: return "Output"
        case .surround: return "3D Surround"
        case .nightMode: return "Night Mode"
        case .ambience: return "Ambience"
        case .spatial: return "Spatial"
        case .width: return "Width"
        case .reverb: return "Reverb"
        case .delay: return "Delay"
        case .clarity: return "Clarity"
        case .multiband: return "Multiband"
        case .pitch: return "Pitch"
        case .balance: return "Balance"
        case .appVolume: return "App volume"
        case .profiles: return "Audio Profiles"
        case .fileBoost: return "File Boost"
        }
    }

    /// Small controls shown as half-width tiles; the rest get a full-width, foldable section.
    public var isCompact: Bool {
        switch self {
        case .preamp, .output, .nightMode, .ambience, .spatial, .width, .reverb, .delay, .clarity, .multiband, .pitch, .balance:
            return true
        default:
            return false
        }
    }

    /// SF Symbol name.
    public var icon: String {
        switch self {
        case .boost: return "speaker.wave.3.fill"
        case .preamp: return "dial.medium"
        case .equalizer: return "slider.vertical.3"
        case .headphones: return "headphones"
        case .output: return "hifispeaker.fill"
        case .surround: return "dot.radiowaves.left.and.right"
        case .nightMode: return "moon.fill"
        case .ambience: return "music.note.house.fill"
        case .spatial: return "circle.dotted.circle"
        case .width: return "arrow.left.and.right"
        case .reverb: return "waveform.path"
        case .delay: return "repeat"
        case .clarity: return "sparkles"
        case .multiband: return "chart.bar.fill"
        case .pitch: return "tuningfork"
        case .balance: return "slider.horizontal.below.rectangle"
        case .appVolume: return "square.grid.2x2"
        case .profiles: return "person.crop.circle"
        case .fileBoost: return "doc.badge.arrow.up"
        }
    }
}

/// One row of the Zen page.
public enum ZenRow: Equatable, Sendable {
    /// One or two compact cards side by side.
    case tiles([ZenCard])
    case wide(ZenCard)
}

/// Editing the Zen page's ordered card list. Every function returns a list without duplicates.
public enum ZenLayout {
    public static let defaultCards: [ZenCard] = [.boost, .equalizer, .output]
    public static let tilesPerRow = 2

    /// Lays the cards out in order: runs of compact cards fill rows of two, large cards take a row each.
    public static func rows(_ cards: [ZenCard]) -> [ZenRow] {
        var rows: [ZenRow] = []
        var pending: [ZenCard] = []
        for card in cards {
            if card.isCompact {
                pending.append(card)
                if pending.count == tilesPerRow { rows.append(.tiles(pending)); pending = [] }
            } else {
                if !pending.isEmpty { rows.append(.tiles(pending)); pending = [] }
                rows.append(.wide(card))
            }
        }
        if !pending.isEmpty { rows.append(.tiles(pending)) }
        return rows
    }

    /// Puts `card` just before `target` (moving it if it's already there); appends when
    /// `target` is nil or not in the list.
    public static func inserting(_ card: ZenCard, before target: ZenCard?, into cards: [ZenCard]) -> [ZenCard] {
        guard card != target else { return cards }
        var result = removing(card, from: cards)
        let index = target.flatMap { result.firstIndex(of: $0) } ?? result.endIndex
        result.insert(card, at: index)
        return result
    }

    /// Moves `card` up (negative) or down (positive) by `offset`, for keyboard reordering.
    public static func moving(_ card: ZenCard, by offset: Int, in cards: [ZenCard]) -> [ZenCard] {
        guard let index = cards.firstIndex(of: card), cards.indices.contains(index + offset) else { return cards }
        var result = cards
        result.swapAt(index, index + offset)
        return result
    }

    public static func removing(_ card: ZenCard, from cards: [ZenCard]) -> [ZenCard] {
        cards.filter { $0 != card }
    }

    /// Cards not on the page, in their natural order.
    public static func available(excluding cards: [ZenCard]) -> [ZenCard] {
        ZenCard.allCases.filter { !cards.contains($0) }
    }

    /// Known cards only, first occurrence kept.
    static func sanitized(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        return raw.filter { ZenCard(rawValue: $0) != nil && seen.insert($0).inserted }
    }
}

extension AudioSettings {
    /// The Zen page's cards. Stored as raw strings so a card a newer version adds doesn't break loading.
    public var zenLayout: [ZenCard] {
        get { zenCards.compactMap(ZenCard.init(rawValue:)) }
        set { zenCards = newValue.map(\.rawValue) }
    }
}
