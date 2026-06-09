import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var appState

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(AppModule.allCases.filter { $0 != .dashboard }) { module in
                        ModuleCard(module: module) {
                            appState.selectedModule = module
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Dashboard")
        .onAppear { appState.refreshDiskStats() }
    }

    private var header: some View {
        HStack(spacing: 24) {
            DiskUsageRing(stats: appState.diskStats)
                .frame(width: 140, height: 140)

            VStack(alignment: .leading, spacing: 6) {
                Text(DiskStatsService.rootVolumeName())
                    .font(.title2)
                    .fontWeight(.semibold)

                if let stats = appState.diskStats {
                    Text("\(SizeFormatter.shared.format(bytes: stats.usedCapacity)) used")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                if !appState.hasFullDiskAccess {
                    Button {
                        appState.showPermissionAlert = true
                    } label: {
                        Label("Full Disk Access not granted", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                    .help("Click to grant Full Disk Access for complete scans.")
                }

                Button {
                    appState.selectedModule = .smartScan
                } label: {
                    Label("Run Smart Scan", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 6)
            }

            Spacer()
        }
    }
}
