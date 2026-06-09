import SwiftUI

/// One drill level of the treemap, drawn in a single Canvas (≤ ~60 rects).
/// Tap a directory to drill in; tap a file to inspect it.
struct TreemapCanvas: View {
    let node: DirNode
    let selectedID: UUID?
    let onDrill: (DirNode) -> Void
    let onSelect: (DirNode) -> Void

    private let spacing: CGFloat = 2

    var body: some View {
        GeometryReader { proxy in
            let tiles = tiles(for: proxy.size)

            Canvas { context, _ in
                for (child, rect) in tiles {
                    let drawRect = rect.insetBy(dx: spacing / 2, dy: spacing / 2)
                    guard drawRect.width > 1, drawRect.height > 1 else { continue }
                    let shape = Path(roundedRect: drawRect, cornerRadius: 3)

                    context.fill(shape, with: .color(color(for: child)))
                    if child.id == selectedID {
                        context.stroke(shape, with: .color(.primary), lineWidth: 2)
                    }

                    if drawRect.width > 64, drawRect.height > 26 {
                        let label = Text("\(child.name)\n\(child.formattedSize)")
                            .font(.caption2)
                            .foregroundStyle(.white)
                        context.draw(
                            label,
                            in: drawRect.insetBy(dx: 5, dy: 3)
                        )
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                guard let (child, _) = tiles.first(where: { $0.1.contains(location) }),
                      !child.isSyntheticOther else { return }
                if child.isDirectory && !child.children.isEmpty {
                    onDrill(child)
                } else {
                    onSelect(child)
                }
            }
        }
    }

    /// Deterministic layout shared by drawing and hit-testing.
    private func tiles(for size: CGSize) -> [(DirNode, CGRect)] {
        let children = node.children
        guard !children.isEmpty else { return [] }
        let rects = TreemapLayout.layout(
            values: children.map { Double(max($0.size, 1)) },
            in: CGRect(origin: .zero, size: size)
        )
        return Array(zip(children, rects))
    }

    private func color(for child: DirNode) -> Color {
        if child.isSyntheticOther {
            return Color(nsColor: .quaternaryLabelColor)
        }
        // Stable hue per name so colors don't shuffle between drills.
        let hue = Double(abs(child.name.hashValue % 12)) / 12.0
        return Color(
            hue: hue,
            saturation: child.isDirectory ? 0.55 : 0.30,
            brightness: child.isDirectory ? 0.72 : 0.62
        )
    }
}
