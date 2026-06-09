import SwiftUI

/// The original large-file scanner, now one module of the suite.
struct LargeFilesView: View {
    @Environment(LargeFilesViewModel.self) private var viewModel

    var body: some View {
        VStack(spacing: 0) {
            ScanControlBar()

            Divider()

            if !viewModel.items.isEmpty {
                FilterBar()
                Divider()
                BulkActionBar()
                Divider()
            }

            if viewModel.scanState == .idle && viewModel.items.isEmpty {
                EmptyStateView(
                    title: "Ready to Scan",
                    systemImage: "magnifyingglass",
                    description: "Set your minimum file size threshold and press Scan to find large files and folders.",
                    actionTitle: "Start Scan",
                    action: { viewModel.startScan() }
                )
            } else if viewModel.items.isEmpty && viewModel.scanState == .completed {
                EmptyStateView(
                    title: "No Items Found",
                    systemImage: "doc.questionmark",
                    description: "No files or folders were found above the minimum size threshold. Try lowering the threshold and scanning again."
                )
            } else {
                FileListView()
            }
        }
        .navigationTitle("Large & Old Files")
        .onAppear { viewModel.checkIndexAvailability() }
        .sheet(isPresented: Binding(
            get: { viewModel.showDeleteConfirmation },
            set: { viewModel.showDeleteConfirmation = $0 }
        ), onDismiss: {
            if let summary = viewModel.lastDeletionSummary, !summary.failures.isEmpty {
                viewModel.showDeletionResults = true
            }
        }) {
            DeleteConfirmationView()
                .environment(viewModel)
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showDeletionResults },
            set: { viewModel.showDeletionResults = $0 }
        )) {
            DeletionResultsView()
                .environment(viewModel)
        }
    }
}
