import Foundation
import Synchronization
import Testing
@testable import SoundBoostCore

let sampleIndex = """
# Index
This is a list of all equalization profiles.

- [1Custom SA02](./crinacle/711%20in-ear/1Custom%20SA02) by crinacle on 711
- [1MORE Aero (ANC Off)](./HypetheSonics/GRAS%20RA0045%20in-ear/1MORE%20Aero%20(ANC%20Off)) by HypetheSonics on GRAS RA0045
- [Sennheiser HD 650](./crinacle/GRAS%2043AG-7%20over-ear/Sennheiser%20HD%20650) by crinacle on GRAS 43AG-7
- [Sennheiser HD 650](./oratory1990/over-ear/Sennheiser%20HD%20650) by oratory1990
- [1Custom SA02](./SomeLab/in-ear/1Custom%20SA02) by SomeLab
- [B&K](./HypetheSonics/Bruel%20&%20Kjaer%205128%20in-ear/B&K) by HypetheSonics on Bruel & Kjaer 5128
- [Evil](./../../etc/passwd) by nobody
- [Evil2](https://example.com/x) by nobody
not a list line
"""

let hd650Text = """
Preamp: -6.1 dB
Filter 1: ON LSC Fc 105 Hz Gain 6.4 dB Q 0.70
Filter 2: ON PK Fc 8800 Hz Gain 5.1 dB Q 1.42
"""

/// A fake network: serves fixed responses and counts requests.
final class FakeFetch: Sendable {
    let responses: [URL: Data]
    let requests = Atomic<Int>(0)
    init(_ responses: [URL: Data]) { self.responses = responses }
    var fetch: AutoEQCatalog.Fetch {
        { url in
            self.requests.add(1, ordering: .relaxed)
            guard let data = self.responses[url] else { throw AutoEQCatalog.Error.downloadFailed }
            return data
        }
    }
}

@Test func indexParsesEntriesAndRejectsUnsafePaths() throws {
    let catalog = AutoEQCatalog.parse(index: sampleIndex)
    // Names only, one entry per model: the preferred lab's measurement wins, whatever the order.
    #expect(catalog.names == ["1Custom SA02", "1MORE Aero (ANC Off)", "B&K", "Sennheiser HD 650"])
    let hd650 = try #require(catalog.entry(named: "Sennheiser HD 650"))
    #expect(hd650.parametricURL.absoluteString ==
        "https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/oratory1990/over-ear/Sennheiser%20HD%20650/Sennheiser%20HD%20650%20ParametricEQ.txt")
    let aero = try #require(catalog.entry(named: "1MORE Aero (ANC Off)"))
    #expect(aero.parametricURL.host == "raw.githubusercontent.com" && aero.parametricURL.scheme == "https")
    #expect(aero.parametricURL.path.hasSuffix("/1MORE Aero (ANC Off)/1MORE Aero (ANC Off) ParametricEQ.txt"))
    #expect(catalog.search("hd 650", limit: 8) == ["Sennheiser HD 650"])
    // Unranked labs: the first listed wins.
    #expect(try #require(catalog.entry(named: "1Custom SA02")).parametricURL.path.contains("/crinacle/"))
    #expect(catalog.search("", limit: 8).isEmpty)
    #expect(AutoEQCatalog.parse(index: "# nothing").names.isEmpty)
}

@Test func catalogUsesFreshCacheRefetchesStaleAndFallsBack() async throws {
    let dir = try tempDir()
    let good = FakeFetch([AutoEQCatalog.indexURL: Data(sampleIndex.utf8)])
    let first = try await AutoEQCatalog.load(cache: dir, fetch: good.fetch)
    #expect(first.names.count == 4 && good.requests.load(ordering: .relaxed) == 1)
    _ = try await AutoEQCatalog.load(cache: dir, fetch: good.fetch)
    #expect(good.requests.load(ordering: .relaxed) == 1)  // fresh cache, no download

    let offline = FakeFetch([:])
    let stale = try await AutoEQCatalog.load(cache: dir, maxAge: 0, fetch: offline.fetch)
    #expect(stale.names.count == 4 && offline.requests.load(ordering: .relaxed) == 1)

    await #expect(throws: AutoEQCatalog.Error.downloadFailed) {
        try await AutoEQCatalog.load(cache: try tempDir(), fetch: offline.fetch)
    }
    let empty = FakeFetch([AutoEQCatalog.indexURL: Data("# Index".utf8)])
    await #expect(throws: AutoEQCatalog.Error.noEntries) {
        try await AutoEQCatalog.load(cache: try tempDir(), fetch: empty.fetch)
    }
    let huge = FakeFetch([AutoEQCatalog.indexURL: Data(count: AutoEQCatalog.maxIndexBytes + 1)])
    await #expect(throws: AutoEQCatalog.Error.tooLarge) {
        try await AutoEQCatalog.load(cache: try tempDir(), fetch: huge.fetch)
    }
}

@Test func catalogDownloadsAndParsesOneProfile() async throws {
    let catalog = AutoEQCatalog.parse(index: sampleIndex)
    let entry = try #require(catalog.entry(named: "Sennheiser HD 650"))
    let net = FakeFetch([entry.parametricURL: Data(hd650Text.utf8)])
    let profile = try await catalog.profile(named: entry.name, fetch: net.fetch)
    #expect(profile.name == "Sennheiser HD 650" && profile.preamp == -6.1 && profile.filters.count == 2)

    await #expect(throws: AutoEQCatalog.Error.unknownModel) {
        try await catalog.profile(named: "Evil", fetch: net.fetch)
    }
    await #expect(throws: AutoEQCatalog.Error.downloadFailed) {
        try await catalog.profile(named: "1Custom SA02", fetch: net.fetch)
    }
}
