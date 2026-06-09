import AppKit
import SwiftUI

struct UninstallerView: View {
    @Environment(UninstallerViewModel.self) private var viewModel

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                VStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading applications…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded:
                content
            }
        }
        .navigationTitle("Uninstaller")
        .onAppear { viewModel.loadIfNeeded() }
        .sheet(isPresented: Binding(
            get: { viewModel.showUninstallConfirmation },
            set: { viewModel.showUninstallConfirmation = $0 }
        )) {
            confirmationSheet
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

    private var content: some View {
        HSplitView {
            appList
                .frame(minWidth: 280, idealWidth: 320, maxWidth: 420)
            detail
                .frame(minWidth: 400, maxWidth: .infinity)
        }
    }

    // MARK: - App list

    private var appList: some View {
        @Bindable var vm = viewModel
        return VStack(spacing: 0) {
            TextField("Search apps", text: $vm.searchText)
                .textFieldStyle(.roundedBorder)
                .padding(8)

            List(selection: Binding(
                get: { viewModel.detail },
                set: { viewModel.select($0) }
            )) {
                Label("Orphaned Leftovers", systemImage: "puzzlepiece.extension")
                    .tag(UninstallerViewModel.Detail.orphans)

                Section("Applications (\(viewModel.filteredApps.count))") {
                    ForEach(viewModel.filteredApps) { app in
                        AppRow(app: app)
                            .tag(UninstallerViewModel.Detail.app(app.id))
                    }
                }
            }
            .listStyle(.inset)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        switch viewModel.detail {
        case .app:
            if let app = viewModel.selectedApp {
                appDetail(app)
            }
        case .orphans:
            orphanDetail
        case nil:
            EmptyStateView(
                title: "Select an App",
                systemImage: "trash.slash",
                description: "Choose an application to see everything it would leave behind — or open Orphaned Leftovers to find traces of apps you already deleted."
            )
        }
    }

    private func appDetail(_ app: InstalledApp) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                    .resizable()
                    .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.title3)
                        .fontWeight(.semibold)
                    if let bundleID = app.bundleID {
                        Text(bundleID)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("App: \(app.formattedSize) · Reclaimable: \(SizeFormatter.shared.format(bytes: viewModel.reclaimableSize))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                Spacer()

                Button(role: .destructive) {
                    viewModel.showUninstallConfirmation = true
                } label: {
                    if viewModel.isWorking {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Uninstall", systemImage: "trash")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(app.isSystemApp || viewModel.isWorking)
                .help(app.isSystemApp
                      ? "System apps are protected and can't be uninstalled."
                      : "Move the app and the checked leftovers to the Trash.")
            }
            .padding()

            if let warning = viewModel.runningAppWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .padding(.bottom, 8)
            }

            Divider()

            if viewModel.isLoadingLeftovers {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("Finding leftovers…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.leftovers.isEmpty {
                EmptyStateView(
                    title: "No Leftovers",
                    systemImage: "checkmark.circle",
                    description: "This app keeps no support files outside its bundle."
                )
            } else {
                LeftoverListView(
                    items: viewModel.leftovers,
                    selection: viewModel.leftoverSelection,
                    onToggle: { viewModel.toggleLeftover($0) }
                )
            }
        }
    }

    private var orphanDetail: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Orphaned Leftovers")
                        .font(.title3)
                        .fontWeight(.semibold)
                    Text("Support files from apps that are no longer installed.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(role: .destructive) {
                    viewModel.removeSelectedOrphans(allowRisky: false)
                } label: {
                    if viewModel.isWorking {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Remove Selected", systemImage: "trash")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(viewModel.selectedOrphans.isEmpty || viewModel.isWorking)
            }
            .padding()

            Divider()

            if viewModel.isLoadingOrphans {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("Scanning for orphans…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.orphans.isEmpty {
                EmptyStateView(
                    title: "No Orphans Found",
                    systemImage: "checkmark.circle",
                    description: "Every support folder maps to an installed app."
                )
            } else {
                LeftoverListView(
                    items: viewModel.orphans,
                    selection: viewModel.orphanSelection,
                    onToggle: { viewModel.toggleOrphan($0) },
                    showOwnerHint: true
                )
            }
        }
    }

    // MARK: - Confirmation

    @ViewBuilder
    private var confirmationSheet: some View {
        if let app = viewModel.selectedApp {
            CleanConfirmationSheet(
                title: "Uninstall \(app.name)?",
                entries: [CleanConfirmationSheet.Entry(
                    path: app.path, size: max(app.size, 0), risk: .review
                )] + viewModel.selectedLeftovers.map {
                    CleanConfirmationSheet.Entry(path: $0.path, size: $0.size, risk: $0.risk)
                },
                mode: .trash,
                onConfirm: { allowRisky in
                    viewModel.showUninstallConfirmation = false
                    viewModel.uninstallSelectedApp(allowRisky: allowRisky)
                },
                onCancel: { viewModel.showUninstallConfirmation = false }
            )
        }
    }
}
