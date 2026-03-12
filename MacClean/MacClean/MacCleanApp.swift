import SwiftUI

@main
struct MacCleanApp: App {
    @State private var viewModel = ScannerViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(viewModel)
                .onAppear {
                    viewModel.checkPermissions()
                }
        }
        .defaultSize(width: 1000, height: 700)

        Settings {
            SettingsView()
                .environment(viewModel)
        }
    }
}
