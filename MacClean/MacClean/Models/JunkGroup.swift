import SwiftUI

/// The System Junk taxonomy. Each kind is scanned by its own rule in `JunkScanner`.
enum JunkKind: String, CaseIterable, Identifiable, Sendable {
    case appCaches
    case browserCaches
    case logs
    case xcodeJunk
    case developerJunk
    case trash
    case mailAttachments
    case oldDownloads
    case brokenPreferences

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appCaches: "App Caches"
        case .browserCaches: "Browser Caches"
        case .logs: "Logs"
        case .xcodeJunk: "Xcode Junk"
        case .developerJunk: "Developer Junk"
        case .trash: "Trash Bins"
        case .mailAttachments: "Mail Attachments"
        case .oldDownloads: "Old Downloads"
        case .brokenPreferences: "Broken Preferences"
        }
    }

    var icon: String {
        switch self {
        case .appCaches: "archivebox"
        case .browserCaches: "safari"
        case .logs: "doc.text"
        case .xcodeJunk: "hammer"
        case .developerJunk: "chevron.left.forwardslash.chevron.right"
        case .trash: "trash"
        case .mailAttachments: "paperclip"
        case .oldDownloads: "arrow.down.circle"
        case .brokenPreferences: "gearshape.2"
        }
    }

    var color: Color {
        switch self {
        case .appCaches: .blue
        case .browserCaches: .cyan
        case .logs: .gray
        case .xcodeJunk: .indigo
        case .developerJunk: .purple
        case .trash: .brown
        case .mailAttachments: .teal
        case .oldDownloads: .orange
        case .brokenPreferences: .pink
        }
    }

    var explanation: String {
        switch self {
        case .appCaches:
            "Temporary data apps store to speed things up. Apps rebuild caches automatically."
        case .browserCaches:
            "Web page caches. Browsers re-download what they need; quit the browser before cleaning."
        case .logs:
            "Diagnostic logs and crash reports. Only useful when debugging a problem."
        case .xcodeJunk:
            "Derived data, device support files, and simulator caches. Xcode regenerates these."
        case .developerJunk:
            "Build artifacts like node_modules and __pycache__. Re-created by your tooling."
        case .trash:
            "Files already in your Trash bins, including external volumes."
        case .mailAttachments:
            "Mail's local copies of attachments you opened. Originals stay in your mailbox."
        case .oldDownloads:
            "Downloads you haven't touched in months. Review before removing."
        case .brokenPreferences:
            "Corrupted preference files that apps can no longer read."
        }
    }

    /// The scanner's risk estimate; the `SafetyEngine` has the final say.
    var defaultRisk: RiskLevel {
        switch self {
        case .appCaches, .browserCaches, .logs, .xcodeJunk, .developerJunk, .trash:
            .safe
        case .mailAttachments, .oldDownloads, .brokenPreferences:
            .review
        }
    }
}

struct JunkItem: Identifiable, Sendable, Hashable {
    let id: UUID
    let url: URL
    let path: String
    let size: Int64
    /// Human-readable label, e.g. the owning app's name.
    let label: String
    /// Secondary text, e.g. a bundle identifier.
    let detail: String?
    let risk: RiskLevel

    init(url: URL, size: Int64, label: String, detail: String? = nil, risk: RiskLevel) {
        self.id = UUID()
        self.url = url
        self.path = url.path(percentEncoded: false)
        self.size = size
        self.label = label
        self.detail = detail
        self.risk = risk
    }

    var formattedSize: String { SizeFormatter.shared.format(bytes: size) }
}

struct JunkGroup: Identifiable, Sendable {
    let kind: JunkKind
    var items: [JunkItem]

    var id: String { kind.id }
    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
}
