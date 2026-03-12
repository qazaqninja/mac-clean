import SwiftUI

struct ContentView: View {
    @Environment(ScannerViewModel.self) private var viewModel

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showPermissionAlert },
            set: { viewModel.showPermissionAlert = $0 }
        )) {
            PermissionAlertView()
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showDeleteConfirmation },
            set: { viewModel.showDeleteConfirmation = $0 }
        )) {
            DeleteConfirmationView()
                .environment(viewModel)
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: Binding(
            get: { viewModel.selectedCategory },
            set: { viewModel.selectedCategory = $0 }
        )) {
            Section("Categories") {
                ForEach(viewModel.categorySummary, id: \.category) { summary in
                    NavigationLink(value: summary.category) {
                        HStack {
                            Label(summary.category.displayName, systemImage: summary.category.icon)
                                .foregroundStyle(summary.category.color)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(SizeFormatter.shared.format(bytes: summary.size))
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                                Text("\(summary.count) items")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                HStack {
                    Text("Total")
                        .fontWeight(.semibold)
                    Spacer()
                    Text(SizeFormatter.shared.format(bytes: viewModel.totalSize))
                        .fontWeight(.bold)
                        .monospacedDigit()
                }
            }

            Section {
                Button {
                    viewModel.selectedCategory = nil
                } label: {
                    Label("Show All", systemImage: "line.3.horizontal.decrease.circle")
                }
                .disabled(viewModel.selectedCategory == nil)
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
    }

    // MARK: - Detail

    private var detail: some View {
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
                emptyState
            } else if viewModel.items.isEmpty && viewModel.scanState == .completed {
                noResultsState
            } else {
                FileListView()
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Ready to Scan", systemImage: "magnifyingglass")
        } description: {
            Text("Set your minimum file size threshold and press Scan to find large files and folders.")
        } actions: {
            Button {
                viewModel.startScan()
            } label: {
                Label("Start Scan", systemImage: "magnifyingglass")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var noResultsState: some View {
        ContentUnavailableView {
            Label("No Items Found", systemImage: "doc.questionmark")
        } description: {
            Text("No files or folders were found above the minimum size threshold. Try lowering the threshold and scanning again.")
        }
    }
}
