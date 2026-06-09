import Foundation
import Observation

/// Where the user's exclusion list is persisted. Kept outside the @MainActor
/// class so `snapshot()` stays callable from any isolation domain.
private enum ExclusionFile {
    static let url: URL = {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        )[0]
        return appSupport.appendingPathComponent("MacClean/exclusions.json")
    }()
}

/// User-managed whitelist of paths MacClean must never touch.
/// The `SafetyEngine` treats excluded paths as forbidden.
@Observable
@MainActor
final class ExclusionStore {
    private(set) var excludedPaths: [String] = []

    init() {
        excludedPaths = Self.snapshot()
    }

    /// Synchronous read of the persisted list, usable from scanners and
    /// services without hopping to the main actor.
    nonisolated static func snapshot() -> [String] {
        guard let data = try? Data(contentsOf: ExclusionFile.url),
              let paths = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return paths
    }

    func add(_ url: URL) {
        let path = url.standardizedFileURL.path(percentEncoded: false).removingTrailingSlash
        guard !excludedPaths.contains(path) else { return }
        excludedPaths.append(path)
        save()
    }

    func remove(_ path: String) {
        excludedPaths.removeAll { $0 == path }
        save()
    }

    private func save() {
        do {
            let dir = ExclusionFile.url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(excludedPaths)
            try data.write(to: ExclusionFile.url, options: .atomic)
        } catch {
            // Persisting is best-effort; the in-memory list still applies this session.
        }
    }
}
