import SwiftUI

/// Post-deletion summary used by the cleanup modules: how much was freed,
/// plus details for anything that was blocked or failed.
struct CleanResultsSheet: View {
    let results: [DeletionResult]
    let freedBytes: Int64
    let onDone: () -> Void

    private var failures: [DeletionResult] { results.filter { !$0.success } }
    private var successCount: Int { results.count - failures.count }

    var body: some View {
        VStack(spacing: 16) {
            if failures.isEmpty {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.green)
                Text("Cleanup Complete")
                    .font(.title2)
                    .fontWeight(.bold)
            } else if successCount == 0 {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.red)
                Text("Cleanup Failed")
                    .font(.title2)
                    .fontWeight(.bold)
            } else {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.orange)
                Text("Cleanup Partially Complete")
                    .font(.title2)
                    .fontWeight(.bold)
            }

            Text("\(successCount) of \(results.count) items removed — \(SizeFormatter.shared.format(bytes: freedBytes)) freed")
                .fontWeight(.medium)

            if !failures.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(failures) { failure in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(failure.url.path(percentEncoded: false))
                                    .font(.caption)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(failure.error ?? "Unknown error")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
            }

            Button("Done", action: onDone)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return)
        }
        .padding(24)
        .frame(width: 480)
    }
}
