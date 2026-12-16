import Foundation
import SoundBoostCore

/// The headphone list, from AutoEq's online index (cached for offline use).
extension AppModel {
    static let headphoneSearchLimit = 8

    static var autoEQCache: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("SoundBoost/AutoEq", isDirectory: true)
    }

    func loadHeadphoneListIfNeeded() async {
        guard headphoneListState == .notLoaded else { return }
        headphoneListState = .loading
        do {
            autoEQCatalog = try await AutoEQCatalog.load(cache: Self.autoEQCache, fetch: AutoEQCatalog.urlSession)
            headphoneListState = .ready
        } catch {
            Self.log.error("AutoEq list unavailable: \(String(describing: error), privacy: .public)")
            headphoneListState = .unavailable
        }
    }

    var headphoneCount: Int {
        autoEQCatalog?.names.count ?? 0
    }

    func searchHeadphones(_ query: String) -> [String] {
        autoEQCatalog?.search(query, limit: Self.headphoneSearchLimit) ?? []
    }

    func selectHeadphone(_ name: String) {
        guard let catalog = autoEQCatalog else { return }
        Task { await download(name, from: catalog) }
    }

    private func download(_ name: String, from catalog: AutoEQCatalog) async {
        do {
            settings.headphoneProfile = try await catalog.profile(named: name, fetch: AutoEQCatalog.urlSession)
            settings.headphoneEQEnabled = true
            notice = nil
        } catch {
            Self.log.error("AutoEq profile download failed: \(String(describing: error), privacy: .public)")
            notice = String(localized: "Couldn't download that headphone's profile. Check your internet connection.")
        }
    }
}
