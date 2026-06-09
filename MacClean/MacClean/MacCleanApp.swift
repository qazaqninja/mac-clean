import SwiftUI

@main
struct MacCleanApp: App {
    @State private var appState = AppState()
    @State private var scannerViewModel = LargeFilesViewModel()
    @AppStorage("showMenuBarExtra") private var showMenuBar = true

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environment(appState)
                .environment(scannerViewModel)
                .onAppear {
                    appState.onLaunch()
                }
        }
        .defaultSize(width: 1100, height: 720)

        MenuBarExtra("MacClean", systemImage: "internaldrive", isInserted: $showMenuBar) {
            MenuBarView()
                .environment(appState)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(appState)
                .environment(scannerViewModel)
        }
    }
}
