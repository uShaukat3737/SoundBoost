import Foundation
import Testing
@testable import SoundBoostCore

@Test func zenLayoutInsertsMovesAndRemovesWithoutDuplicates() {
    let start: [ZenCard] = [.boost, .equalizer, .output]
    #expect(ZenLayout.inserting(.surround, before: nil, into: start) == [.boost, .equalizer, .output, .surround])
    #expect(ZenLayout.inserting(.surround, before: .equalizer, into: start) == [.boost, .surround, .equalizer, .output])
    // Moving a card that's already there.
    #expect(ZenLayout.inserting(.output, before: .boost, into: start) == [.output, .boost, .equalizer])
    #expect(ZenLayout.inserting(.boost, before: nil, into: start) == [.equalizer, .output, .boost])
    #expect(ZenLayout.inserting(.boost, before: .boost, into: start) == start)
    // A target that isn't in the list appends.
    #expect(ZenLayout.inserting(.reverb, before: .delay, into: start) == start + [.reverb])
    #expect(ZenLayout.removing(.equalizer, from: start) == [.boost, .output])
    #expect(ZenLayout.removing(.delay, from: start) == start)
    #expect(ZenLayout.available(excluding: start) == ZenCard.allCases.filter { !start.contains($0) })
    #expect(ZenLayout.available(excluding: ZenCard.allCases).isEmpty)
}

@Test func zenSettingsDefaultSanitizeAndSurviveUnknownCards() throws {
    let old = try JSONDecoder().decode(AudioSettings.self, from: Data(#"{"boostDB": 3}"#.utf8))
    #expect(!old.zenMode && old.zenLayout == ZenLayout.defaultCards)

    let future = try JSONDecoder().decode(AudioSettings.self,
        from: Data(#"{"zenMode": true, "zenCards": ["surround", "hologram", "boost", "surround"]}"#.utf8))
    #expect(future.zenMode)
    #expect(future.clamped().zenLayout == [.surround, .boost])

    var s = AudioSettings()
    s.zenLayout = []
    #expect(s.clamped().zenLayout.isEmpty)  // an empty Zen page is allowed
    s.zenLayout = [.fileBoost, .pitch]
    #expect(s.zenCards == ["fileBoost", "pitch"])
    #expect(ZenCard.allCases.allSatisfy { !$0.title.isEmpty && !$0.icon.isEmpty })
}

@Test func zenRowsPairCompactCardsAndKeepLargeOnesWide() {
    #expect(ZenLayout.rows([]).isEmpty)
    #expect(ZenLayout.rows([.equalizer]) == [.wide(.equalizer)])
    #expect(ZenLayout.rows([.reverb]) == [.tiles([.reverb])])
    #expect(ZenLayout.rows([.boost, .reverb, .delay, .pitch, .equalizer, .balance]) == [
        .wide(.boost), .tiles([.reverb, .delay]), .tiles([.pitch]), .wide(.equalizer), .tiles([.balance]),
    ])
    #expect(ZenLayout.rows([.nightMode, .width, .clarity, .multiband]) == [.tiles([.nightMode, .width]), .tiles([.clarity, .multiband])])
    #expect(ZenCard.allCases.filter(\.isCompact) == [
        .preamp, .output, .nightMode, .ambience, .spatial, .width, .reverb, .delay, .clarity, .multiband, .pitch, .balance,
    ])
}

@Test func zenMovingIgnoresACardThatIsNotInTheList() {
    let start: [ZenCard] = [.boost, .equalizer, .output]
    #expect(ZenLayout.moving(.reverb, by: -1, in: start) == start)
}

@Test func zenMovingStopsAtTheEnds() {
    let start: [ZenCard] = [.boost, .equalizer, .output]
    #expect(ZenLayout.moving(.boost, by: -1, in: start) == start)
    #expect(ZenLayout.moving(.output, by: 1, in: start) == start)
}

@Test func zenMovingSwapsWithTheNeighbour() {
    let start: [ZenCard] = [.boost, .equalizer, .output]
    #expect(ZenLayout.moving(.equalizer, by: -1, in: start) == [.equalizer, .boost, .output])
    #expect(ZenLayout.moving(.equalizer, by: 1, in: start) == [.boost, .output, .equalizer])
}
