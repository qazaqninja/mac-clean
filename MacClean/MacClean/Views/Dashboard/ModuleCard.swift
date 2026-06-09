import SwiftUI

/// Clickable card on the dashboard grid; navigates to its module.
struct ModuleCard: View {
    let module: AppModule
    var summary: String? = nil
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: module.icon)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(height: 28)

                Text(module.displayName)
                    .font(.headline)

                Text(summary ?? module.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(
                        color: .black.opacity(isHovering ? 0.18 : 0.08),
                        radius: isHovering ? 6 : 3,
                        y: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { isHovering = hovering }
        }
    }
}
