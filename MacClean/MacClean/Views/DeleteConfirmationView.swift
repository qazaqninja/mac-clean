import SwiftUI

struct DeleteConfirmationView: View {
    @Environment(ScannerViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: viewModel.deletionMode == .trash ? "trash" : "trash.slash")
                .font(.system(size: 36))
                .foregroundStyle(.red)

            Text(viewModel.deletionMode == .trash ? "Move to Trash?" : "Delete Permanently?")
                .font(.title2)
                .fontWeight(.bold)

            if viewModel.deletionMode == .permanent {
                Label("This action cannot be undone!", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .fontWeight(.semibold)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(viewModel.selectedItems.count) items — \(SizeFormatter.shared.format(bytes: viewModel.totalSelectedSize))")
                    .fontWeight(.medium)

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

            HStack(spacing: 12) {
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                Button(role: .destructive) {
                    viewModel.deleteSelected()
                    dismiss()
                } label: {
                    Text(viewModel.deletionMode == .trash ? "Move to Trash" : "Delete Permanently")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.return)
            }
        }
        .padding(24)
        .frame(width: 500)
    }
}
