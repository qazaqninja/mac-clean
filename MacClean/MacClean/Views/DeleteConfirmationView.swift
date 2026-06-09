import SwiftUI

struct DeleteConfirmationView: View {
    @Environment(LargeFilesViewModel.self) private var viewModel
    @State private var allowRisky = false

    private var riskCounts: [(RiskLevel, Int)] {
        RiskLevel.allCases.compactMap { level in
            let count = viewModel.selectedItems.filter { $0.riskLevel == level }.count
            return count > 0 ? (level, count) : nil
        }
    }

    private var riskyCount: Int {
        viewModel.selectedItems.filter { $0.riskLevel == .risky }.count
    }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: viewModel.deletionMode == .trash ? "trash" : "trash.slash")
                .font(.system(size: 36))
                .foregroundStyle(.red)

            Text(viewModel.deletionMode == .trash ? "Move to Trash?" : "Delete Permanently?")
                .font(.title2)
                .fontWeight(.bold)

            if viewModel.deletionMode == .permanent {
                Label(
                    "Only verified-safe items are deleted permanently; the rest go to the Trash.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundStyle(.orange)
                .font(.caption)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(viewModel.selectedItems.count) items — \(SizeFormatter.shared.format(bytes: viewModel.totalSelectedSize))")
                        .fontWeight(.medium)

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(riskCounts, id: \.0) { level, count in
                            HStack(spacing: 2) {
                                RiskBadge(level: level)
                                Text("× \(count)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                }

                if viewModel.totalSelectedSize > 1_073_741_824 { // > 1 GB
                    Label("Large deletion (> 1 GB)", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.caption)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(viewModel.selectedItems.prefix(20)) { item in
                            HStack {
                                Text(item.formattedSize)
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 60, alignment: .trailing)
                                Text(item.path)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        if viewModel.selectedItems.count > 20 {
                            Text("... and \(viewModel.selectedItems.count - 20) more")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxHeight: 200)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if riskyCount > 0 {
                Toggle(isOn: $allowRisky) {
                    Text("Also delete \(riskyCount) risky item\(riskyCount == 1 ? "" : "s") — I understand they may break apps or lose data")
                        .font(.caption)
                }
                .toggleStyle(.checkbox)
            }

            HStack(spacing: 12) {
                Button("Cancel") {
                    viewModel.showDeleteConfirmation = false
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                Button(role: .destructive) {
                    viewModel.deleteSelected(allowRisky: allowRisky)
                    viewModel.showDeleteConfirmation = false
                } label: {
                    Text(viewModel.deletionMode == .trash ? "Move to Trash" : "Delete Permanently")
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
