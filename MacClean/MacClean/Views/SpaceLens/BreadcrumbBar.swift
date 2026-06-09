import SwiftUI

/// Drill path: each component jumps back to that level.
struct BreadcrumbBar: View {
    let stack: [DirNode]
    let onJump: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(stack.enumerated()), id: \.element.id) { depth, node in
                    if depth > 0 {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Button {
                        onJump(depth)
                    } label: {
                        Text(node.name)
                            .font(.callout)
                            .fontWeight(depth == stack.count - 1 ? .semibold : .regular)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .disabled(depth == stack.count - 1)
                }

                if let current = stack.last {
                    Text("— \(current.formattedSize)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }
}
