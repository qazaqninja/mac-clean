import Foundation

enum DeletionMode: String, CaseIterable, Identifiable {
    case trash = "Move to Trash"
    case permanent = "Delete Permanently"

    var id: String { rawValue }
}

struct DeletionResult: Identifiable, Sendable {
    let id = UUID()
    let url: URL
    let success: Bool
    let error: String?
}

enum DeletionService {
    /// Safety-gated deletion — the enforcement point for `SafetyEngine`.
    ///
    /// Every URL is re-classified at deletion time (stale scan results or a
    /// buggy selection can't bypass the rules):
    /// - `.forbidden` items are dropped with an error result.
    /// - `.risky` items are dropped unless `allowRisky` (set only by the
    ///   explicit confirmation flow).
    /// - Permanent deletion is honored only for independently-verified-safe
    ///   items; everything else falls back to the Trash.
    static func validateAndDelete(
        items: [(url: URL, suggestedRisk: RiskLevel)],
        mode: DeletionMode,
        engine: SafetyEngine,
        allowRisky: Bool = false
    ) async -> [DeletionResult] {
        var blocked: [DeletionResult] = []
        var deletable: [(URL, DeletionMode)] = []

        for (url, suggested) in items {
            let risk = engine.classify(url, suggested: suggested, atLeast: suggested)
            switch risk {
            case .forbidden:
                blocked.append(DeletionResult(
                    url: url,
                    success: false,
                    error: "Protected by MacClean's safety rules — not deleted."
                ))
            case .risky where !allowRisky:
                blocked.append(DeletionResult(
                    url: url,
                    success: false,
                    error: "Marked risky — enable risky deletions in the confirmation dialog to proceed."
                ))
            default:
                let effectiveMode: DeletionMode =
                    (mode == .permanent && risk != .safe) ? .trash : mode
                deletable.append((url, effectiveMode))
            }
        }

        return blocked + (await perform(deletable))
    }

    /// Unvalidated deletion for callers that have already gone through
    /// `validateAndDelete` semantics elsewhere. Prefer `validateAndDelete`.
    static func delete(urls: [URL], mode: DeletionMode) async -> [DeletionResult] {
        await perform(urls.map { ($0, mode) })
    }

    private static func perform(_ batch: [(URL, DeletionMode)]) async -> [DeletionResult] {
        guard !batch.isEmpty else { return [] }
        // Hop off the caller's actor: trashing thousands of files must not
        // block the UI.
        return await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            return batch.map { url, mode in
                do {
                    switch mode {
                    case .trash:
                        try fm.trashItem(at: url, resultingItemURL: nil)
                    case .permanent:
                        try fm.removeItem(at: url)
                    }
                    return DeletionResult(url: url, success: true, error: nil)
                } catch {
                    return DeletionResult(
                        url: url, success: false, error: error.localizedDescription
                    )
                }
            }
        }.value
    }
}
