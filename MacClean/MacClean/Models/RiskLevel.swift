import SwiftUI

/// How dangerous it is to delete a given item. Higher raw value = more dangerous.
enum RiskLevel: Int, Comparable, Sendable, Codable, CaseIterable {
    /// Regenerable data (caches, logs, derived build products). Safe to auto-select.
    case safe = 0
    /// Probably fine, but the user should look first (old downloads, name-matched leftovers).
    case review = 1
    /// Could break things or lose data — requires explicit confirmation.
    case risky = 2
    /// Never deletable through MacClean (system roots, user data stores).
    case forbidden = 3

    static func < (lhs: RiskLevel, rhs: RiskLevel) -> Bool { lhs.rawValue < rhs.rawValue }

    var displayName: String {
        switch self {
        case .safe: "Safe"
        case .review: "Review"
        case .risky: "Risky"
        case .forbidden: "Protected"
        }
    }

    var icon: String {
        switch self {
        case .safe: "checkmark.shield"
        case .review: "eye"
        case .risky: "exclamationmark.triangle"
        case .forbidden: "lock.shield"
        }
    }

    var color: Color {
        switch self {
        case .safe: .green
        case .review: .blue
        case .risky: .orange
        case .forbidden: .red
        }
    }

    var explanation: String {
        switch self {
        case .safe: "Regenerable data like caches and logs. Apps recreate these as needed."
        case .review: "Usually fine to remove, but check that you no longer need it."
        case .risky: "Removing this may break apps or lose data. Delete only if you are sure."
        case .forbidden: "Protected system or personal data. MacClean will never delete this."
        }
    }
}
