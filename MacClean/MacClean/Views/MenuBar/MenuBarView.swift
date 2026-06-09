import AppKit
import SwiftUI

/// Content of the menu bar extra: disk gauge, quick actions.
struct MenuBarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 12) {
            DiskUsageRing(stats: appState.diskStats, lineWidth: 10)
                .frame(width: 110, height: 110)
                .padding(.top, 4)

            if let stats = appState.diskStats {
                Text("\(SizeFormatter.shared.format(bytes: stats.usedCapacity)) of \(SizeFormatter.shared.format(bytes: stats.totalCapacity)) used")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Divider()

            VStack(spacing: 6) {
                Button {
                    openMainWindow()
                } label: {
                    Label("Open MacClean", systemImage: "macwindow")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button {
                    appState.selectedModule = .smartScan
                    openMainWindow()
                    appState.smartScan.startScan()
                } label: {
                    Label("Run Smart Scan", systemImage: "sparkles")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.borderless)

            Divider()

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit MacClean", systemImage: "power")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(width: 230)
        .onAppear { appState.refreshDiskStats() }
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
