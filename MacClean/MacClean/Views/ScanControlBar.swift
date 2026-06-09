import SwiftUI

struct ScanControlBar: View {
    @Environment(LargeFilesViewModel.self) private var viewModel
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var vm = viewModel

        HStack(spacing: 12) {
            // Threshold slider (logarithmic: 10MB to 10GB)
            VStack(alignment: .leading, spacing: 2) {
                Text("Min size: \(SizeFormatter.shared.format(bytes: viewModel.configuration.minimumSizeBytes))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { log10(Double(viewModel.configuration.minimumSizeBytes)) },
                        set: { viewModel.configuration.minimumSizeBytes = Int64(pow(10, $0)) }
                    ),
                    in: 7...10, // 10MB to 10GB
                    step: 0.1
                )
            }
            .frame(width: 200)

            Divider()
                .frame(height: 30)

            // Scan / Cancel button
            if viewModel.scanState == .scanning {
                Button("Cancel", role: .destructive) {
                    viewModel.cancelScan()
                }
                .buttonStyle(.bordered)

                ProgressView()
                    .controlSize(.small)

                if let progress = viewModel.progress {
                    Text("\(progress.filesScanned) files scanned")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                Button {
                    viewModel.startScan()
                } label: {
                    Label("Scan", systemImage: "magnifyingglass")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)

                if viewModel.indexAvailable {
                    Button {
                        viewModel.loadFromIndex()
                    } label: {
                        Label("From Disk Map", systemImage: "chart.pie")
                    }
                    .buttonStyle(.bordered)
                    .help("Instantly reuse the file list from the last Space Lens scan.")
                }
            }

            Spacer()

            // Stats
            if !viewModel.items.isEmpty {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(viewModel.items.count) items found")
                        .font(.caption)
                    Text(SizeFormatter.shared.format(bytes: viewModel.totalSize))
                        .font(.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.secondary)
            }

            if let scanError = viewModel.scanError {
                Label(scanError, systemImage: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else if viewModel.scanState == .completed && viewModel.skippedDirectories > 0 {
                Button {
                    appState.showPermissionAlert = true
                } label: {
                    Label("\(viewModel.skippedDirectories) directories skipped", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .help("Some directories could not be scanned due to missing permissions. Click to grant Full Disk Access.")
            } else if !appState.hasFullDiskAccess {
                Label("Limited scan", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}
