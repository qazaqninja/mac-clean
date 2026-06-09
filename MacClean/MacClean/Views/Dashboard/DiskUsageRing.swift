import SwiftUI

/// Circular gauge of boot-volume usage, with free space in the center.
struct DiskUsageRing: View {
    let stats: DiskStats?
    var lineWidth: CGFloat = 14

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: stats?.usedFraction ?? 0)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.snappy(duration: 0.8), value: stats?.usedFraction)

            VStack(spacing: 2) {
                if let stats {
                    Text(SizeFormatter.shared.format(bytes: stats.availableCapacity))
                        .font(.title3)
                        .fontWeight(.bold)
                        .monospacedDigit()
                    Text("free of \(SizeFormatter.shared.format(bytes: stats.totalCapacity))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("—")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var ringColor: Color {
        let fraction = stats?.usedFraction ?? 0
        if fraction > 0.9 { return .red }
        if fraction > 0.75 { return .orange }
        return .accentColor
    }
}
