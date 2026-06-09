import SwiftUI

/// Generic pre-deletion confirmation used by the cleanup modules.
/// Shows a risk breakdown; risky items require an explicit extra toggle.
struct CleanConfirmationSheet: View {
    struct Entry: Identifiable {
        let id = UUID()
        let path: String
        let size: Int64
        let risk: RiskLevel
    }

    let title: String
    let entries: [Entry]
    let mode: DeletionMode
    let onConfirm: (_ allowRisky: Bool) -> Void
    let onCancel: () -> Void

    @State private var allowRisky = false

    private var totalSize: Int64 { entries.reduce(0) { $0 + $1.size } }
    private var riskCounts: [(RiskLevel, Int)] {
        RiskLevel.allCases.compactMap { level in
            let count = entries.filter { $0.risk == level }.count
            return count > 0 ? (level, count) : nil
        }
    }
    private var riskyCount: Int { entries.filter { $0.risk == .risky }.count }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: mode == .trash ? "trash" : "trash.slash")
                .font(.system(size: 36))
                .foregroundStyle(.red)

            Text(title)
                .font(.title2)
                .fontWeight(.bold)

            Text("\(entries.count) items — \(SizeFormatter.shared.format(bytes: totalSize))")
                .fontWeight(.medium)

            HStack(spacing: 8) {
                ForEach(riskCounts, id: \.0) { level, count in
                    HStack(spacing: 4) {
                        RiskBadge(level: level)
                        Text("× \(count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            if mode == .permanent {
                Label(
                    "Only verified-safe items are deleted permanently; the rest go to the Trash.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption)
                .foregroundStyle(.orange)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(entries.prefix(20)) { entry in
                        HStack {
                            Text(SizeFormatter.shared.format(bytes: entry.size))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 70, alignment: .trailing)
                            Text(entry.path)
                                .font(.caption)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    if entries.count > 20 {
                        Text("… and \(entries.count - 20) more")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)

            if riskyCount > 0 {
                Toggle(isOn: $allowRisky) {
                    Text("Also delete \(riskyCount) risky item\(riskyCount == 1 ? "" : "s") — I understand they may break apps or lose data")
                        .font(.caption)
                }
                .toggleStyle(.checkbox)
            }

            HStack(spacing: 12) {
                Button("Cancel", action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                Button(role: .destructive) {
                    onConfirm(allowRisky)
                } label: {
                    Text(mode == .trash ? "Move to Trash" : "Delete")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.return)
            }
        }
        .padding(24)
        .frame(width: 520)
    }
}
