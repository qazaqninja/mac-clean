import Foundation

struct InstalledApp: Identifiable, Sendable, Hashable {
    /// Bundle path doubles as a stable id.
    var id: String { path }
    let bundleURL: URL
    let path: String
    let bundleID: String?
    let name: String
    let version: String?
    /// -1 while the size is still being computed.
    var size: Int64
    /// Apps in /System/Applications are listable but never uninstallable.
    let isSystemApp: Bool

    var formattedSize: String {
        size < 0 ? "—" : SizeFormatter.shared.format(bytes: size)
    }
}

/// How confidently a leftover was matched to its app.
enum LeftoverMatchTier: Int, Sendable, Comparable {
    /// Exact bundle-identifier match.
    case exactBundleID = 0
    /// Bundle id appears inside the name (team-id-prefixed group containers,
    /// `<bundleID>.helper` launch agents).
    case bundleIDPrefix = 1
    /// Folder merely named like the app — the classic uninstaller foot-gun.
    case nameMatch = 2

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var displayName: String {
        switch self {
        case .exactBundleID: "Exact match"
        case .bundleIDPrefix: "Related"
        case .nameMatch: "Name match"
        }
    }
}

enum LeftoverKind: String, CaseIterable, Identifiable, Sendable {
    case applicationSupport
    case caches
    case preferences
    case containers
    case groupContainers
    case launchAgents
    case launchDaemons
    case logs
    case savedState
    case webData
    case receipts

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .applicationSupport: "Application Support"
        case .caches: "Caches"
        case .preferences: "Preferences"
        case .containers: "Containers"
        case .groupContainers: "Group Containers"
        case .launchAgents: "Launch Agents"
        case .launchDaemons: "Launch Daemons"
        case .logs: "Logs"
        case .savedState: "Saved State"
        case .webData: "Web Data"
        case .receipts: "Package Receipts"
        }
    }

    var icon: String {
        switch self {
        case .applicationSupport: "folder.badge.gearshape"
        case .caches: "archivebox"
        case .preferences: "gearshape"
        case .containers: "shippingbox"
        case .groupContainers: "shippingbox.and.arrow.backward"
        case .launchAgents: "play.circle"
        case .launchDaemons: "play.circle.fill"
        case .logs: "doc.text"
        case .savedState: "clock.arrow.circlepath"
        case .webData: "globe"
        case .receipts: "doc.plaintext"
        }
    }
}

struct LeftoverItem: Identifiable, Sendable, Hashable {
    let id: UUID
    let url: URL
    let path: String
    let kind: LeftoverKind
    let size: Int64
    let matchTier: LeftoverMatchTier
    let risk: RiskLevel
    /// For orphan-mode results: the bundle-id-ish name the entry was grouped by.
    let ownerHint: String?

    init(
        url: URL,
        kind: LeftoverKind,
        size: Int64,
        matchTier: LeftoverMatchTier,
        risk: RiskLevel,
        ownerHint: String? = nil
    ) {
        self.id = UUID()
        self.url = url
        self.path = url.path(percentEncoded: false)
        self.kind = kind
        self.size = size
        self.matchTier = matchTier
        self.risk = risk
        self.ownerHint = ownerHint
    }

    var formattedSize: String { SizeFormatter.shared.format(bytes: size) }
}
