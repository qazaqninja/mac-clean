import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .sheet(isPresented: Binding(
            get: { appState.showPermissionAlert },
            set: { appState.showPermissionAlert = $0 }
        )) {
            PermissionAlertView()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: Binding(
            get: { Optional(appState.selectedModule) },
            set: { if let module = $0 { appState.selectedModule = module } }
        )) {
            ForEach(AppModule.sidebarSections) { section in
                Section(section.title) {
                    ForEach(section.modules) { module in
                        Label(module.displayName, systemImage: module.icon)
                            .tag(module)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 190, ideal: 220)
    }

    // MARK: - Detail router

    @ViewBuilder
    private var detail: some View {
        switch appState.selectedModule {
        case .dashboard:
            DashboardView()
        case .smartScan:
            SmartScanView()
                .environment(appState.smartScan)
        case .systemJunk:
            SystemJunkView()
                .environment(appState.systemJunk)
        case .uninstaller:
            UninstallerView()
                .environment(appState.uninstaller)
        case .duplicates:
            DuplicatesView()
                .environment(appState.duplicates)
        case .spaceLens:
            SpaceLensView()
                .environment(appState.spaceLens)
        case .largeFiles:
            LargeFilesView()
        case .maintenance:
            MaintenanceView()
                .environment(appState.maintenance)
        }
    }
}
