import Testing
@testable import SoundBoostCore

@Test func parserRejectsFilesWithoutUsableFilters() {
    #expect(throws: AutoEQParser.Error.noFilters) { try AutoEQParser.parse("", name: "x") }
    #expect(throws: AutoEQParser.Error.noFilters) { try AutoEQParser.parse("hello\nworld", name: "x") }
    #expect(throws: AutoEQParser.Error.noFilters) {
        try AutoEQParser.parse("Preamp: -3 dB\nFilter 1: OFF PK Fc 100 Hz Gain 3 dB Q 1", name: "x")
    }
    #expect(throws: AutoEQParser.Error.noFilters) {
        try AutoEQParser.parse("Filter 1: ON PK Fc abc Hz Gain 3 dB Q 1", name: "x")
    }
    #expect(throws: AutoEQParser.Error.tooLarge) {
        try AutoEQParser.parse(String(repeating: "a", count: AutoEQParser.maxBytes + 1), name: "x")
    }
}

@Test func parserReadsPreampAndAllFilterKinds() throws {
    let text = """
    Preamp: -6.4 dB
    Filter 1: ON LSC Fc 105 Hz Gain 6.2 dB Q 0.70
    Filter 2: ON PK Fc 2430 Hz Gain 3.4 dB Q 1.81
    Filter 3: OFF PK Fc 3000 Hz Gain 9 dB Q 1
    Filter 4: ON HSC Fc 10000 Hz Gain -2.0 dB
    Filter 5: ON PK Fc 90000 Hz Gain 3 dB Q 1
    """
    let p = try AutoEQParser.parse(text, name: "Sennheiser HD 600")
    #expect(p.name == "Sennheiser HD 600")
    #expect(p.preamp == -6.4)
    #expect(p.filters == [
        ParametricFilter(kind: .lowShelf, frequency: 105, gain: 6.2, q: 0.7),
        ParametricFilter(kind: .peak, frequency: 2_430, gain: 3.4, q: 1.81),
        ParametricFilter(kind: .highShelf, frequency: 10_000, gain: -2, q: AutoEQParser.defaultQ),
        ParametricFilter(kind: .peak, frequency: 20_000, gain: 3, q: 1),
    ])
}
