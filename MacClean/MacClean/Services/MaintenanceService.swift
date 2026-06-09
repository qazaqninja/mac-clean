import Foundation

enum MaintenanceService {
    /// Executes a maintenance task and returns a human-readable summary.
    /// Admin tasks batch their commands so the user sees exactly one
    /// password prompt per click.
    static func run(_ task: MaintenanceTask) async throws -> String {
        switch task {
        case .purgeUserCaches:
            return await purgeUserCaches()

        case .flushDNS:
            _ = try await PrivilegedRunner.runAsAdmin(
                "dscacheutil -flushcache && killall -HUP mDNSResponder"
            )
            return "DNS cache flushed."

        case .rebuildSpotlight:
            let output = try await PrivilegedRunner.runAsAdmin("mdutil -E /")
            return output.isEmpty ? "Spotlight re-indexing started." : output

        case .runPeriodicScripts:
            _ = try await PrivilegedRunner.runAsAdmin("periodic daily weekly monthly")
            return "Daily, weekly, and monthly scripts completed."

        case .freeRAM:
            _ = try await PrivilegedRunner.runAsAdmin("purge")
            return "Memory caches purged."

        case .deleteUnavailableSimulators:
            let output = try await PrivilegedRunner.run("xcrun simctl delete unavailable")
            return output.isEmpty ? "Unavailable simulators removed." : output
        }
    }

    /// In-process cache purge — goes through the safety engine like every
    /// other deletion, and permanently removes only verified-safe items.
    private static func purgeUserCaches() async -> String {
        let cachesDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches")
        let children = cachesDir.shallowChildren()
        guard !children.isEmpty else { return "No caches to purge." }

        let sizes = children.map { $0.allocatedSize() }
        let payload = children.map { (url: $0, suggestedRisk: RiskLevel.safe) }
        let results = await DeletionService.validateAndDelete(
            items: payload,
            mode: .permanent,
            engine: SafetyEngine.current(),
            allowRisky: false
        )

        let sizeByURL = Dictionary(
            zip(children, sizes), uniquingKeysWith: { first, _ in first }
        )
        let succeeded = results.filter(\.success)
        let freed = succeeded.reduce(Int64(0)) { $0 + (sizeByURL[$1.url] ?? 0) }
        let skipped = results.count - succeeded.count

        var summary = "Removed \(succeeded.count) cache folders — \(SizeFormatter.shared.format(bytes: freed)) freed."
        if skipped > 0 {
            summary += " \(skipped) in use or protected."
        }
        return summary
    }
}
