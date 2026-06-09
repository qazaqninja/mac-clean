import SwiftUI

struct DeletionResultsView: View {
    @Environment(LargeFilesViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            if let summary = viewModel.lastDeletionSummary {
                let allFailed = summary.successCount == 0

                Image(systemName: allFailed ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(allFailed ? .red : .orange)

                Text("Some Items Could Not Be Deleted")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("\(summary.successCount) of \(summary.totalCount) items deleted successfully")
                    .foregroundStyle(.secondary)

                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(summary.failures.enumerated()), id: \.offset) { _, failure in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(failure.path)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(failure.error)
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 200)
            }

            Button("Done") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(width: 480)
    }
}
