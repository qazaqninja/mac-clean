import Foundation

/// Pure, Sendable classifier that decides how dangerous deleting a path is.
/// Deny rules run first; for unknown territory the engine can only *raise*
/// the scanner's suggested risk — it never lowers `.risky` or `.forbidden`.
struct SafetyEngine: Sendable {
    /// Normalized absolute paths the user has protected via Settings.
    let exclusions: [String]

    init(exclusions: [String] = []) {
        self.exclusions = exclusions.map(\.removingTrailingSlash)
    }

    /// Engine seeded with the persisted user exclusion list. Usable from any
    /// isolation domain (reads the JSON snapshot synchronously).
    static func current() -> SafetyEngine {
        SafetyEngine(exclusions: ExclusionStore.snapshot())
    }

    /// - Parameters:
    ///   - suggested: the scanner's risk estimate; the engine may raise it and
    ///     only lowers it inside the independent safe allowlist.
    ///   - atLeast: a floor the result can never drop below — for scanner
    ///     knowledge the allowlist can't see (e.g. the owning app is running).
    func classify(_ url: URL, suggested: RiskLevel = .review, atLeast floor: RiskLevel = .safe) -> RiskLevel {
        let path = url.standardizedFileURL.path(percentEncoded: false).removingTrailingSlash
        return max(baseClassification(path: path, suggested: suggested), floor)
    }

    private func baseClassification(path: String, suggested: RiskLevel) -> RiskLevel {
        if suggested == .forbidden || isForbidden(path) { return .forbidden }
        if isExcluded(path) { return .forbidden }
        if suggested == .risky { return .risky }
        if isSafelisted(path) { return .safe }
        // Defense in depth: outside known-safe territory nothing is auto-cleanable,
        // even if a scanner claimed it was safe.
        return suggested == .safe ? .review : suggested
    }

    // MARK: - Deny rules

    private func isForbidden(_ path: String) -> Bool {
        if SafetyRules.forbiddenNodes.contains(path) { return true }

        for root in SafetyRules.forbiddenSubtrees where path == root || path.isPathInside(root) {
            return true
        }

        // Deleting an ancestor of the home directory would take everything with it.
        if SafetyRules.homePath.isPathInside(path) { return true }

        // Never let the app delete itself.
        let bundlePath = Bundle.main.bundleURL.standardizedFileURL
            .path(percentEncoded: false).removingTrailingSlash
        if path == bundlePath || bundlePath.isPathInside(path) { return true }

        let components = path.split(separator: "/").map(String.init)

        // Mounted volume roots and the per-volume trash scaffolding dirs.
        if components.count == 2 && components[0] == "Volumes" { return true }
        if let idx = components.firstIndex(of: ".Trashes"), components.count <= idx + 2 {
            return true
        }

        for component in components {
            if SafetyRules.forbiddenComponents.contains(component) { return true }
            for suffix in SafetyRules.forbiddenComponentSuffixes where component.hasSuffix(suffix) {
                return true
            }
        }
        return false
    }

    private func isExcluded(_ path: String) -> Bool {
        // An item is blocked if it IS an exclusion, lives inside one, or
        // would take one down with it (is an ancestor of one).
        exclusions.contains { path == $0 || path.isPathInside($0) || $0.isPathInside(path) }
    }

    // MARK: - Safe allowlist

    private func isSafelisted(_ path: String) -> Bool {
        for root in SafetyRules.safeContentRoots where path == root || path.isPathInside(root) {
            return true
        }

        let components = path.split(separator: "/").map(String.init)
        if components.contains(where: { SafetyRules.safeDeveloperMarkers.contains($0) }) {
            return true
        }
        // Contents of per-volume trashes (the scaffolding dirs themselves are forbidden above).
        if let idx = components.firstIndex(of: ".Trashes"), components.count > idx + 2 {
            return true
        }
        return false
    }
}
