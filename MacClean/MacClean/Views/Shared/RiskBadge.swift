import SwiftUI

/// Compact capsule showing an item's deletion-risk classification.
struct RiskBadge: View {
    let level: RiskLevel

    var body: some View {
        Label(level.displayName, systemImage: level.icon)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundStyle(level.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(level.color.opacity(0.12), in: Capsule())
            .help(level.explanation)
    }
}
