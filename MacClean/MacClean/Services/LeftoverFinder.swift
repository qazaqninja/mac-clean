import Foundation

/// Maps an app (bundle id + name) to the support files it leaves around the
/// system, and finds orphaned leftovers from already-deleted apps.
///
/// Matching is bundle-id-first. Name matches are the classic uninstaller
/// foot-gun, so they are last-resort, guarded, and never auto-selected.
enum LeftoverFinder {
    /// Common words that must never drive a name-tier match.
    private static let nameStoplist: Set<String> = [
        "mail", "notes", "music", "photos", "books", "maps", "news", "home",
        "files", "documents", "backup", "backups", "library", "preview",
        "support", "shared", "system", "default", "google", "apple", "adobe",
        "microsoft", "updates", "cache", "caches", "logs", "tools", "utilities",
    ]

    private static var home: String { NSHomeDirectory() }

    private struct Domain {
        let path: String
        let kind: LeftoverKind
        /// System-wide domains get a risk floor of `.risky` (plan §9).
        let isSystemDomain: Bool

        init(_ path: String, _ kind: LeftoverKind, system: Bool = false) {
            self.path = path
            self.kind = kind
            self.isSystemDomain = system
        }
    }

    private static var domains: [Domain] {
        [
            Domain(home + "/Library/Application Support", .applicationSupport),
            Domain(home + "/Library/Caches", .caches),
            Domain(home + "/Library/Logs", .logs),
            Domain(home + "/Library/HTTPStorages", .webData),
            Domain(home + "/Library/WebKit", .webData),
            Domain(home + "/Library/Containers", .containers),
            Domain(home + "/Library/Group Containers", .groupContainers),
            Domain(home + "/Library/LaunchAgents", .launchAgents),
            Domain("/Library/LaunchAgents", .launchAgents, system: true),
            Domain("/Library/LaunchDaemons", .launchDaemons, system: true),
            Domain("/Library/Application Support", .applicationSupport, system: true),
        ]
    }

    // MARK: - Per-app leftovers

    static func findLeftovers(
        bundleID: String?,
        appName: String,
        engine: SafetyEngine
    ) async -> [LeftoverItem] {
        var items: [LeftoverItem] = []

        for domain in domains {
            let domainURL = URL(fileURLWithPath: domain.path)
            for child in domainURL.shallowChildren() {
                guard let tier = matchTier(
                    entryName: child.lastPathComponent,
                    bundleID: bundleID,
                    appName: appName,
                    kind: domain.kind
                ) else { continue }

                let suggested: RiskLevel = domain.isSystemDomain || tier == .nameMatch
                    ? (domain.isSystemDomain ? .risky : .review)
                    : .review
                items.append(LeftoverItem(
                    url: child,
                    kind: domain.kind,
                    size: child.allocatedSize(),
                    matchTier: tier,
                    risk: engine.classify(child, suggested: suggested, atLeast: suggested)
                ))
            }
        }

        if let bundleID {
            items += preferences(bundleID: bundleID, engine: engine)
            items += savedState(bundleID: bundleID, engine: engine)
            items += receipts(bundleID: bundleID)
        }

        return items.sorted {
            if $0.matchTier != $1.matchTier { return $0.matchTier < $1.matchTier }
            return $0.size > $1.size
        }
    }

    /// Internal (not private) so the matching tiers stay unit-testable.
    static func matchTier(
        entryName: String,
        bundleID: String?,
        appName: String,
        kind: LeftoverKind
    ) -> LeftoverMatchTier? {
        if let bundleID {
            if entryName == bundleID { return .exactBundleID }
            // Team-id-prefixed group containers ("ABC123.com.vendor.app"),
            // helper agents ("com.vendor.app.helper.plist"), etc.
            if entryName.contains(bundleID) { return .bundleIDPrefix }
        }

        // Name tier: heavily guarded, and never inside Containers
        // (container names are bundle ids by construction).
        guard kind != .containers, kind != .groupContainers,
              kind != .launchAgents, kind != .launchDaemons else { return nil }
        let normalized = appName.lowercased()
        guard normalized.count >= 5, !nameStoplist.contains(normalized) else { return nil }
        return entryName.lowercased() == normalized ? .nameMatch : nil
    }

    private static func preferences(bundleID: String, engine: SafetyEngine) -> [LeftoverItem] {
        let prefsDir = URL(fileURLWithPath: home + "/Library/Preferences")
        return prefsDir.shallowChildren().compactMap { child in
            let name = child.lastPathComponent
            guard name == "\(bundleID).plist" || name.hasPrefix("\(bundleID).") else {
                return nil
            }
            return LeftoverItem(
                url: child,
                kind: .preferences,
                size: child.allocatedSize(),
                matchTier: name == "\(bundleID).plist" ? .exactBundleID : .bundleIDPrefix,
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            )
        }
    }

    private static func savedState(bundleID: String, engine: SafetyEngine) -> [LeftoverItem] {
        let stateURL = URL(
            fileURLWithPath: home + "/Library/Saved Application State/\(bundleID).savedState"
        )
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return [] }
        return [LeftoverItem(
            url: stateURL,
            kind: .savedState,
            size: stateURL.allocatedSize(),
            matchTier: .exactBundleID,
            risk: engine.classify(stateURL, suggested: .review)
        )]
    }

    /// Read-only: receipts are shown for context but never deletable here
    /// (forgetting a receipt requires sudo pkgutil).
    private static func receipts(bundleID: String) -> [LeftoverItem] {
        let vendorPrefix = bundleID.split(separator: ".").prefix(2).joined(separator: ".")
        guard vendorPrefix.contains(".") else { return [] }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/pkgutil")
        process.arguments = ["--pkgs=\(NSRegularExpression.escapedPattern(for: vendorPrefix))\\..*"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        guard (try? process.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, let output = String(data: data, encoding: .utf8)
        else { return [] }

        return output.split(separator: "\n").map { pkg in
            LeftoverItem(
                url: URL(fileURLWithPath: "/var/db/receipts/\(pkg).plist"),
                kind: .receipts,
                size: 0,
                matchTier: .bundleIDPrefix,
                risk: .forbidden,  // display-only
                ownerHint: String(pkg)
            )
        }
    }

    // MARK: - Orphan mode

    /// Bundle-id-shaped entries whose app is no longer installed.
    static func findOrphans(
        installedApps: [InstalledApp],
        engine: SafetyEngine
    ) async -> [LeftoverItem] {
        let installedIDs = Set(installedApps.compactMap(\.bundleID))
        // Vendor prefixes ("com.vendor") of everything installed: helper ids
        // like com.microsoft.autoupdate2 belong to installed vendors and are
        // not orphans.
        let installedVendors = Set(installedIDs.compactMap { id -> String? in
            let parts = id.split(separator: ".")
            guard parts.count >= 2 else { return nil }
            return parts.prefix(2).joined(separator: ".").lowercased()
        })

        var items: [LeftoverItem] = []
        for domain in domains where !domain.isSystemDomain {
            let domainURL = URL(fileURLWithPath: domain.path)
            for child in domainURL.shallowChildren() {
                var name = child.lastPathComponent
                if domain.kind == .groupContainers {
                    // Strip the team-id prefix ("ABC123.com.vendor.app").
                    name = name.split(separator: ".").dropFirst().joined(separator: ".")
                }
                guard looksLikeBundleID(name) else { continue }
                let lower = name.lowercased()
                guard !lower.hasPrefix("com.apple.") else { continue }
                guard !installedIDs.contains(name) else { continue }
                let vendor = lower.split(separator: ".").prefix(2).joined(separator: ".")
                guard !installedVendors.contains(vendor) else { continue }

                let size = child.allocatedSize()
                guard size > 0 else { continue }
                items.append(LeftoverItem(
                    url: child,
                    kind: domain.kind,
                    size: size,
                    matchTier: .bundleIDPrefix,
                    risk: engine.classify(child, suggested: .review, atLeast: .review),
                    ownerHint: name
                ))
            }
        }
        return items.sorted { $0.size > $1.size }
    }

    /// "tld.vendor.product"-shaped, without resorting to regex literals.
    private static func looksLikeBundleID(_ name: String) -> Bool {
        guard !name.contains(" ") else { return false }
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts.allSatisfy({ !$0.isEmpty }) else { return false }
        let tld = parts[0]
        return tld.count >= 2 && tld.count <= 6 && tld.allSatisfy(\.isLetter)
    }
}
