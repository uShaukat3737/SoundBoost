import Foundation

/// One headphone measurement in AutoEq's results index.
public struct AutoEQEntry: Equatable, Sendable {
    /// The model's name as AutoEq lists it.
    public let name: String
    public let parametricURL: URL
}

/// The AutoEq headphone list (github.com/jaakkopasanen/AutoEq, results/INDEX.md).
/// The index is cached for a week; profiles download on demand.
public struct AutoEQCatalog: Sendable {
    public typealias Fetch = @Sendable (URL) async throws -> Data

    public enum Error: Swift.Error, Equatable {
        case downloadFailed, tooLarge, noEntries, unknownModel
    }

    static let resultsBase = URL(string: "https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/")!
    public static let indexURL = resultsBase.appendingPathComponent("INDEX.md")
    static let maxIndexBytes = 4 * 1_024 * 1_024
    static let cacheFile = "autoeq-index.md"
    public static let defaultMaxAge: TimeInterval = 7 * 24 * 60 * 60
    /// When several labs measured a model, the first of these wins; unlisted labs rank last, first listed first.
    // ponytail: a fixed ranking by reputation; offer a per-model choice if users ask for it.
    static let preferredSources = ["oratory1990", "crinacle", "Innerfidelity", "Rtings", "Headphone.com Legacy"]

    public let names: [String]
    private let entries: [String: AutoEQEntry]
    private let lowercasedNames: [String]

    public static func parse(index: String) -> AutoEQCatalog {
        // `- [Name](./Source/rig/Model) by source[ on rig]`
        let line = /^- \[(.+)\]\(\.\/(.+)\) by (.+?)(?: on .+)?$/
        var entries: [String: (entry: AutoEQEntry, rank: Int)] = [:]
        for raw in index.split(whereSeparator: \.isNewline) {
            guard let match = String(raw).wholeMatch(of: line),
                  let path = String(match.2).removingPercentEncoding, isSafe(path) else { continue }
            let model = (path as NSString).lastPathComponent
            let url = resultsBase.appendingPathComponent(path).appendingPathComponent("\(model) ParametricEQ.txt")
            let name = String(match.1)
            let rank = preferredSources.firstIndex(of: String(match.3)) ?? preferredSources.count
            if let existing = entries[name], existing.rank <= rank { continue }
            entries[name] = (AutoEQEntry(name: name, parametricURL: url), rank)
        }
        return AutoEQCatalog(entries: entries.mapValues(\.entry))
    }

    private init(entries: [String: AutoEQEntry]) {
        self.entries = entries
        names = entries.keys.sorted { $0.caseInsensitiveCompare($1) == .orderedAscending }
        lowercasedNames = names.map { $0.lowercased() }
    }

    /// Relative, no parent references: every profile URL stays under the results folder.
    private static func isSafe(_ path: String) -> Bool {
        !path.hasPrefix("/") && !path.contains("\\") && !path.split(separator: "/").contains("..") && !path.contains("://")
    }

    public func entry(named name: String) -> AutoEQEntry? { entries[name] }

    /// Every word must appear in the name.
    public func search(_ query: String, limit: Int) -> [String] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return [] }
        return Array(lowercasedNames.indices.lazy.filter { i in words.allSatisfy(lowercasedNames[i].contains) }
            .prefix(limit).map { names[$0] })
    }

    /// Uses the cached index while it's younger than `maxAge`; otherwise downloads it,
    /// falling back to the old copy when offline.
    public static func load(cache: URL, maxAge: TimeInterval = defaultMaxAge, fetch: Fetch) async throws -> AutoEQCatalog {
        let file = cache.appendingPathComponent(cacheFile)
        let cached = (try? String(contentsOf: file, encoding: .utf8)).map(parse(index:))
        let modified = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
        if let cached, !cached.names.isEmpty, let modified, Date().timeIntervalSince(modified) < maxAge { return cached }
        do {
            let text = try await download(indexURL, limit: maxIndexBytes, fetch: fetch)
            let fresh = parse(index: text)
            guard !fresh.names.isEmpty else { throw Error.noEntries }
            try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
            try text.write(to: file, atomically: true, encoding: .utf8)
            return fresh
        } catch {
            if let cached, !cached.names.isEmpty { return cached }
            throw error
        }
    }

    /// Downloads and parses one model's ParametricEQ.txt; only names from the index are accepted.
    public func profile(named name: String, fetch: Fetch) async throws -> HeadphoneProfile {
        guard let entry = entries[name] else { throw Error.unknownModel }
        let text = try await Self.download(entry.parametricURL, limit: AutoEQParser.maxBytes, fetch: fetch)
        return try AutoEQParser.parse(text, name: name)
    }

    private static func download(_ url: URL, limit: Int, fetch: Fetch) async throws -> String {
        let data: Data
        do { data = try await fetch(url) } catch { throw Error.downloadFailed }
        guard data.count <= limit else { throw Error.tooLarge }
        guard let text = String(data: data, encoding: .utf8) else { throw Error.downloadFailed }
        return text
    }

    /// The real network: HTTPS only, HTTP 200 only.
    public static let urlSession: Fetch = { url in
        guard url.scheme == "https" else { throw Error.downloadFailed }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Error.downloadFailed }
        return data
    }
}
