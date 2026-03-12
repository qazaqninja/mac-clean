import SwiftUI

struct CategoryBadge: View {
    let category: CleanupCategory

    var body: some View {
        Label(category.displayName, systemImage: category.icon)
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(category.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(category.color.opacity(0.12), in: Capsule())
    }
}
