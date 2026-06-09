import AppKit
import Foundation
import Observation

/// App-wide state: module navigation, Full Disk Access, disk stats, and the
/// user exclusion list. Module view models stay focused on their own scans.
@Observable
@MainActor
final class AppState {
    var selectedModule: AppModule = .dashboard
    var hasFullDiskAccess: Bool = false
    var showPermissionAlert: Bool = false
    var diskStats: DiskStats?

    let exclusionStore = ExclusionStore()

    // Module view models live here so results survive navigation and can be
    // shared (Smart Scan feeds the same instances the modules display).
    let systemJunk = SystemJunkViewModel()
    let uninstaller = UninstallerViewModel()
    let duplicates = DuplicatesViewModel()
    let spaceLens = SpaceLensViewModel()
    let maintenance = MaintenanceViewModel()
    let smartScan: SmartScanViewModel

    private var lifecycleObserver: Any?

    init() {
        smartScan = SmartScanViewModel(
            systemJunk: systemJunk,
            duplicates: duplicates,
            uninstaller: uninstaller
        )
    }

    /// Fresh engine reflecting the current exclusion list.
    var safetyEngine: SafetyEngine {
        SafetyEngine(exclusions: exclusionStore.excludedPaths)
    }

    func onLaunch() {
        refreshDiskStats()
        checkPermissions()
        startObservingAppLifecycle()
    }

    func checkPermissions() {
        hasFullDiskAccess = PermissionChecker.hasFullDiskAccess()
        if !hasFullDiskAccess {
            showPermissionAlert = true
        }
    }

    func refreshDiskStats() {
        diskStats = DiskStatsService.rootVolumeStats()
    }

    /// Re-check FDA (and refresh disk numbers) whenever the user switches back
    /// from System Settings.
    private func startObservingAppLifecycle() {
        guard lifecycleObserver == nil else { return }
        lifecycleObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let hadAccess = self.hasFullDiskAccess
                self.hasFullDiskAccess = PermissionChecker.hasFullDiskAccess()
                if !hadAccess && self.hasFullDiskAccess {
                    self.showPermissionAlert = false
                }
                self.refreshDiskStats()
            }
        }
    }
}
