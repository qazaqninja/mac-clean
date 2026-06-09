import AppKit
import SwiftUI

struct SystemJunkView: View {
    @Environment(SystemJunkViewModel.self) private var viewModel

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle:
                EmptyStateView(
                    title: "Scan for System Junk",
                    systemImage: "internaldrive",
                    description: "Find app caches, logs, Xcode junk, Trash contents, old downloads, and more. Items the safety engine verifies as regenerable are pre-selected.",
                    actionTitle: "Scan",
                    action: { viewModel.startScan() }
                )
            case .scanning:
                scanningState
            case .completed:
                if viewModel.groups.isEmpty {
                    EmptyStateView(
                        title: "No Junk Found",
                        systemImage: "sparkles",
                        description: viewModel.scanError ?? "Your Mac looks clean. Nothing matched the junk rules.",
                        actionTitle: "Scan Again",
                        action: { viewModel.startScan() }
                    )
                } else {
                    results
                }
            }
        }
        .navigationTitle("System Junk")
        .toolbar {
            if viewModel.state == .completed {
                Button {
                    viewModel.startScan()
                } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
                .help("Scan again")
            }
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showCleanConfirmation },
            set: { viewModel.showCleanConfirmation = $0 }
        )) {
            CleanConfirmationSheet(
                title: viewModel.deletionMode == .trash ? "Move Junk to Trash?" : "Delete Junk?",
                entries: viewModel.selectedItems.map {
                    CleanConfirmationSheet.Entry(path: $0.path, size: $0.size, risk: $0.risk)
                },
                mode: viewModel.deletionMode,
                onConfirm: { allowRisky in
                    viewModel.showCleanConfirmation = false
                    viewModel.clean(allowRisky: allowRisky)
                },
                onCancel: { viewModel.showCleanConfirmation = false }
            )
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showResults },
            set: { viewModel.showResults = $0 }
        )) {
            CleanResultsSheet(
                results: viewModel.lastResults,
                freedBytes: viewModel.lastFreedBytes,
                onDone: { viewModel.showResults = false }
            )
        }
    }

    // MARK: - Scanning

    private var scanningState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text(viewModel.progressMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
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
            HSplitView {
                groupList
                    .frame(minWidth: 260, idealWidth: 300, maxWidth: 380)
                itemDetail
                    .frame(minWidth: 380, maxWidth: .infinity)
            }
            Divider()
            cleanBar
        }
    }

    private var groupList: some View {
        List(selection: Binding(
            get: { viewModel.selectedKind },
            set: { viewModel.selectedKind = $0 }
        )) {
            ForEach(viewModel.groups) { group in
                JunkGroupRow(group: group)
                    .tag(group.kind)
            }
        }
        .listStyle(.inset)
    }

    @ViewBuilder
    private var itemDetail: some View {
        if let group = viewModel.currentGroup {
            VStack(spacing: 0) {
                HStack {
                    Text(group.kind.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal)
                .padding(.vertical, 6)

                Divider()

                Table(group.items) {
                    TableColumn("") { item in
                        Toggle("", isOn: Binding(
                            get: { viewModel.selection.contains(item.id) },
                            set: { _ in viewModel.toggleItem(item) }
                        ))
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                        .disabled(item.risk == .forbidden)
                    }
                    .width(30)

                    TableColumn("Size") { item in
                        Text(item.formattedSize)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 70, max: 100)

                    TableColumn("Risk") { item in
                        RiskBadge(level: item.risk)
                    }
                    .width(min: 70, max: 100)

                    TableColumn("Item") { item in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.label)
                                .lineLimit(1)
                            if let detail = item.detail {
                                Text(detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .help(item.path)
                    }

                    TableColumn("") { item in
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([item.url])
                        } label: {
                            Image(systemName: "magnifyingglass.circle")
                        }
                        .buttonStyle(.plain)
                        .help("Reveal in Finder")
                    }
                    .width(30)
                }
            }
        } else {
            EmptyStateView(
                title: "Select a Category",
                systemImage: "square.grid.2x2",
                description: "Choose a junk category on the left to review its items."
            )
        }
    }

    private var cleanBar: some View {
        HStack(spacing: 12) {
            Text("\(viewModel.selectedItems.count) items selected — \(SizeFormatter.shared.format(bytes: viewModel.selectedSize))")
                .font(.callout)
                .monospacedDigit()

            Spacer()

            @Bindable var vm = viewModel
            Picker("", selection: $vm.deletionMode) {
                ForEach(DeletionMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 280)

            Button {
                viewModel.showCleanConfirmation = true
            } label: {
                if viewModel.isCleaning {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Label("Clean", systemImage: "sparkles")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.selectedItems.isEmpty || viewModel.isCleaning)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }
}
