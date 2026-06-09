import AppKit
import SwiftUI

struct SpaceLensView: View {
    @Environment(SpaceLensViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel
        Group {
            switch viewModel.state {
            case .idle:
                idleState
            case .indexing:
                indexingState
            case .ready:
                content
            }
        }
        .navigationTitle("Space Lens")
        .toolbar {
            if viewModel.state == .ready {
                Picker("Root", selection: $vm.rootChoice) {
                    ForEach(SpaceLensViewModel.RootChoice.allCases) { choice in
                        Text(choice.rawValue).tag(choice)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    viewModel.startIndex()
                } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
                .help("Rebuild the disk map")
            }
        }
        .sheet(isPresented: $vm.showResults) {
            CleanResultsSheet(
                results: viewModel.lastResults,
                freedBytes: viewModel.lastFreedBytes,
                onDone: { viewModel.showResults = false }
            )
        }
    }

    // MARK: - States

    private var idleState: some View {
        @Bindable var vm = viewModel
        return VStack(spacing: 20) {
            Image(systemName: "chart.pie")
                .font(.system(size: 40))
                .foregroundStyle(Color.accentColor)

            Text("Map Your Disk")
                .font(.title2)
                .fontWeight(.bold)

            Text("Space Lens builds an interactive map of what's filling your disk. Click a folder to drill in; click a file to inspect or trash it.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if let error = viewModel.indexError {
                Label(error, systemImage: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Picker("Scan", selection: $vm.rootChoice) {
                ForEach(SpaceLensViewModel.RootChoice.allCases) { choice in
                    Text(choice.rawValue).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 280)
            .labelsHidden()

            Button {
                viewModel.startIndex()
            } label: {
                Label("Build Disk Map", systemImage: "square.grid.3x3.square")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var indexingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Indexing… \(viewModel.directoriesIndexed) folders")
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
            Button("Cancel") {
                viewModel.cancelIndex()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Map

    private var content: some View {
        VStack(spacing: 0) {
            if viewModel.needsRescan {
                HStack {
                    Label("The map is out of date after the last deletion.", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button("Rescan") {
                        viewModel.startIndex()
                    }
                    .controlSize(.small)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                Divider()
            }

            BreadcrumbBar(stack: viewModel.drillStack) { depth in
                viewModel.drillTo(depth: depth)
            }

            Divider()

            HSplitView {
                if let current = viewModel.currentNode {
                    TreemapCanvas(
                        node: current,
                        selectedID: viewModel.selectedNode?.id,
                        onDrill: { viewModel.drill(into: $0) },
                        onSelect: { viewModel.select($0) }
                    )
                    .padding(6)
                    .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
                }

                inspector
                    .frame(minWidth: 220, idealWidth: 250, maxWidth: 320)
            }
        }
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let node = viewModel.selectedNode {
                let risk = viewModel.risk(for: node)

                Text(node.name)
                    .font(.headline)
                    .lineLimit(2)

                Text(node.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .truncationMode(.middle)
                    .textSelection(.enabled)

                LabeledContent("Size", value: node.formattedSize)
                    .font(.callout)

                RiskBadge(level: risk)

                Divider()

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([node.url])
                } label: {
                    Label("Reveal in Finder", systemImage: "magnifyingglass.circle")
                }

                if risk == .forbidden {
                    Label("Protected — cannot be deleted.", systemImage: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Button(role: .destructive) {
                        viewModel.trashSelected()
                    } label: {
                        if viewModel.isDeleting {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("Move to Trash", systemImage: "trash")
                        }
                    }
                    .disabled(viewModel.isDeleting)
                }

                Spacer()
            } else {
                Text("Inspector")
                    .font(.headline)
                Text("Click a file in the map to inspect it. Click a folder to drill in; use the breadcrumb to come back up.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            if let indexedAt = viewModel.indexedAt {
                Text("Indexed \(indexedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
