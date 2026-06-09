import SwiftUI

struct SmartScanView: View {
    @Environment(AppState.self) private var appState
    @Environment(SmartScanViewModel.self) private var viewModel

    private let trackedModules: [AppModule] = [.systemJunk, .duplicates, .uninstaller]

    var body: some View {
        @Bindable var vm = viewModel
        Group {
            switch viewModel.state {
            case .idle:
                idleState
            case .scanning:
                scanningState
            case .completed:
                completedState
            }
        }
        .navigationTitle("Smart Scan")
        .sheet(isPresented: $vm.showCleanConfirmation) {
            CleanConfirmationSheet(
                title: "Clean Safe Items?",
                entries: viewModel.safeJunkItems.map {
                    CleanConfirmationSheet.Entry(path: $0.path, size: $0.size, risk: $0.risk)
                },
                mode: .trash,
                onConfirm: { _ in
                    viewModel.showCleanConfirmation = false
                    viewModel.cleanSafeItems()
                },
                onCancel: { viewModel.showCleanConfirmation = false }
            )
        }
        .sheet(isPresented: $vm.showCleanResults) {
            CleanResultsSheet(
                results: viewModel.cleanResults,
                freedBytes: viewModel.cleanFreedBytes,
                onDone: { viewModel.showCleanResults = false }
            )
        }
    }

    // MARK: - Idle

    private var idleState: some View {
        VStack(spacing: 20) {
            Image(systemName: "sparkles")
                .font(.system(size: 44))
                .foregroundStyle(Color.accentColor)

            Text("Smart Scan")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("One click scans System Junk, finds duplicates in Downloads and Desktop, and looks for leftovers from deleted apps. Only items the safety engine verifies as regenerable are cleaned automatically.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            Button {
                viewModel.startScan()
            } label: {
                Label("Start Smart Scan", systemImage: "sparkles")
                    .font(.title3)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: .command)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // MARK: - Scanning

    private var scanningState: some View {
        VStack(spacing: 24) {
            ProgressView()
                .controlSize(.extraLarge)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(trackedModules) { module in
                    HStack(spacing: 8) {
                        switch viewModel.moduleStates[module] ?? .pending {
                        case .done:
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        case .running:
                            ProgressView()
                                .controlSize(.small)
                        case .pending:
                            Image(systemName: "circle")
                                .foregroundStyle(.tertiary)
                        }
                        Text(module.displayName)
                            .font(.callout)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Completed

    private var completedState: some View {
        VStack(spacing: 20) {
            Text("Scan Complete")
                .font(.title)
                .fontWeight(.bold)

            HStack(spacing: 12) {
                ForEach(viewModel.summaries) { summary in
                    summaryCard(summary)
                }
            }
            .frame(maxWidth: 760)

            if viewModel.safeBytes > 0 {
                Button {
                    viewModel.showCleanConfirmation = true
                } label: {
                    Group {
                        if viewModel.isCleaning {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label(
                                "Clean Safe Items — \(SizeFormatter.shared.format(bytes: viewModel.safeBytes))",
                                systemImage: "sparkles"
                            )
                        }
                    }
                    .font(.title3)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isCleaning)
            } else {
                Label("Nothing verified-safe left to clean automatically.", systemImage: "checkmark.seal")
                    .foregroundStyle(.secondary)
            }

            Button("Scan Again") {
                viewModel.startScan()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func summaryCard(_ summary: SmartScanViewModel.ModuleSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(summary.module.displayName, systemImage: summary.module.icon)
                .font(.headline)

            Text(summary.headline)
                .font(.title2)
                .fontWeight(.bold)
                .monospacedDigit()
                .contentTransition(.numericText())

            Text(summary.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)

            Button("Review") {
                appState.selectedModule = summary.module
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
        )
    }
}
