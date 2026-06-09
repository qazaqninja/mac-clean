import CoreGraphics
import Foundation

/// Squarified treemap (Bruls, Huizing, van Wijk): greedily fills rows along
/// the shorter side, keeping aspect ratios as close to 1 as possible.
/// Pure function — unit-testable without UI.
enum TreemapLayout {
    /// - Parameter values: weights, assumed sorted descending for best results.
    /// - Returns: one rect per value, same order, tiling `rect` exactly.
    static func layout(values: [Double], in rect: CGRect) -> [CGRect] {
        guard !values.isEmpty, rect.width > 0, rect.height > 0 else {
            return Array(repeating: .zero, count: values.count)
        }

        let total = values.reduce(0, +)
        guard total > 0 else {
            return Array(repeating: .zero, count: values.count)
        }

        // Scale weights to areas in display units.
        let scale = (rect.width * rect.height) / CGFloat(total)
        let areas = values.map { max(CGFloat($0) * scale, 0.0001) }

        var result: [CGRect] = []
        result.reserveCapacity(areas.count)

        var remaining = rect
        var row: [CGFloat] = []
        var index = 0

        func worstAspect(_ row: [CGFloat], side: CGFloat) -> CGFloat {
            guard let maxArea = row.max(), let minArea = row.min(), side > 0 else {
                return .greatestFiniteMagnitude
            }
            let sum = row.reduce(0, +)
            guard sum > 0 else { return .greatestFiniteMagnitude }
            let sideSq = side * side
            let sumSq = sum * sum
            return max(sideSq * maxArea / sumSq, sumSq / (sideSq * minArea))
        }

        /// Lay the current row along the shorter side of `remaining`.
        func placeRow(_ row: [CGFloat]) {
            let sum = row.reduce(0, +)
            guard sum > 0 else { return }

            if remaining.width >= remaining.height {
                // Vertical strip on the left.
                let stripWidth = sum / remaining.height
                var y = remaining.minY
                for area in row {
                    let h = area / stripWidth
                    result.append(CGRect(x: remaining.minX, y: y, width: stripWidth, height: h))
                    y += h
                }
                remaining = CGRect(
                    x: remaining.minX + stripWidth, y: remaining.minY,
                    width: remaining.width - stripWidth, height: remaining.height
                )
            } else {
                // Horizontal strip on top.
                let stripHeight = sum / remaining.width
                var x = remaining.minX
                for area in row {
                    let w = area / stripHeight
                    result.append(CGRect(x: x, y: remaining.minY, width: w, height: stripHeight))
                    x += w
                }
                remaining = CGRect(
                    x: remaining.minX, y: remaining.minY + stripHeight,
                    width: remaining.width, height: remaining.height - stripHeight
                )
            }
        }

        while index < areas.count {
            let area = areas[index]
            let side = min(remaining.width, remaining.height)
            if row.isEmpty
                || worstAspect(row + [area], side: side) <= worstAspect(row, side: side) {
                row.append(area)
                index += 1
            } else {
                placeRow(row)
                row = []
            }
        }
        placeRow(row)

        return result
    }
}
