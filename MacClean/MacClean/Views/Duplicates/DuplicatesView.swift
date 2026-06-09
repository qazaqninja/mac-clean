import QuickLook
import SwiftUI

struct DuplicatesView: View {
    @Environment(DuplicatesViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel
        Group {
            switch viewModel.state {
            case .idle:
                scopePicker
            case .scanning:
                scanningState
            case .completed:
                if viewModel.groups.isEmpty {
                    EmptyStateView(
                        title: "No Duplicates Found",
                        systemImage: "checkmark.circle",
                        description: viewModel.scanError
                            ?? "No identical files were found in the selected folders.",
                        actionTitle: "Scan Again",
                        action: { viewModel.state = .idle }
                    )
                } else {
                    results
                }
            }
        }
        .navigationTitle("Duplicates")
        .quickLookPreview($vm.previewURL)
        .toolbar {
            if viewModel.state == .completed && !viewModel.groups.isEmpty {
                Menu {
                    ForEach(DuplicatesViewModel.KeepPolicy.allCases) { policy in
                        Button(policy.rawValue) {
                            viewModel.smartSelect(policy)
                        }
                    }
                    Divider()
                    Button("Deselect All") {
                        viewModel.deselectAll()
                    }
                } label: {
                    Label("Smart Select", systemImage: "wand.and.stars")
                }
                Button {
                    viewModel.state = .idle
                } label: {
                    Label("New Scan", systemImage: "arrow.clockwise")
                }
            }
        }
        .sheet(isPresented: $vm.showCleanConfirmation) {
            CleanConfirmationSheet(
                title: "Move Duplicates to Trash?",
                entries: viewModel.selectedMembers.map {
                    CleanConfirmationSheet.Entry(
                        path: $0.member.path, size: $0.group.fileSize, risk: .review
                    )
                },
                mode: .trash,
                onConfirm: { allowRisky in
                    viewModel.showCleanConfirmation = false
                    viewModel.clean(allowRisky: allowRisky)
                },
                onCancel: { viewModel.showCleanConfirmation = false }
            )
        }
        .sheet(isPresented: $vm.showResults) {
            CleanResultsSheet(
                results: viewModel.lastResults,
                freedBytes: viewModel.lastFreedBytes,
                onDone: { viewModel.showResults = false }
            )
        }
    }

    // MARK: - Scope picker (pre-scan)

    private var scopePicker: some View {
        @Bindable var vm = viewModel
        return VStack(spacing: 20) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 40))
                .foregroundStyle(Color.accentColor)

            Text("Find Duplicate Files")
                .font(.title2)
                .fontWeight(.bold)

            Text("Files are compared by content (SHA-256), not by name. At least one copy of every file is always kept.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            GroupBox("Folders to scan") {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach($vm.scopes) { $scope in
                        Toggle(scope.name, isOn: $scope.isEnabled)
                            .toggleStyle(.checkbox)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
            .frame(maxWidth: 320)

            HStack {
                Text("Minimum size: \(SizeFormatter.shared.format(bytes: viewModel.minimumSizeBytes))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Slider(
                    value: Binding(
                        get: { log10(Double(vm.minimumSizeBytes)) },
                        set: { vm.minimumSizeBytes = Int64(pow(10, $0)) }
                    ),
                    in: 5...9  // 100 KB to 1 GB
                )
                .frame(width: 180)
            }

            Button {
                viewModel.startScan()
            } label: {
                Label("Scan for Duplicates", systemImage: "magnifyingglass")
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.scopes.contains(where: \.isEnabled))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // MARK: - Scanning

    private var scanningState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text(viewModel.progressMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button("Cancel") {
                viewModel.cancelScan()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Results

    private var results: some View {
        VStack(spacing: 0) {
            List {
                ForEach(viewModel.groups) { group in
                    DuplicateGroupRow(group: group)
                }
            }
            .listStyle(.inset)

            Divider()

            HStack(spacing: 12) {
                Text("\(viewModel.groups.count) duplicate sets — \(SizeFormatter.shared.format(bytes: viewModel.totalWasted)) wasted")
                    .font(.callout)
                    .monospacedDigit()

                Spacer()

                Text("\(viewModel.selectedMembers.count) selected — \(SizeFormatter.shared.format(bytes: viewModel.selectedSize))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                Button {
                    viewModel.showCleanConfirmation = true
                } label: {
                    if viewModel.isCleaning {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Remove Duplicates", systemImage: "trash")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.selectedMembers.isEmpty || viewModel.isCleaning)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
    }
}
