import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class UninstallerViewModel {
    enum State: Equatable {
        case idle, loading, loaded
    }

    /// What the detail pane shows.
    enum Detail: Hashable {
        case app(InstalledApp.ID)
        case orphans
    }

    var state: State = .idle
    var apps: [InstalledApp] = []
    var searchText = ""
    var detail: Detail?

    var leftovers: [LeftoverItem] = []
    var leftoverSelection: Set<UUID> = []
    var isLoadingLeftovers = false

    var orphans: [LeftoverItem] = []
    var orphanSelection: Set<UUID> = []
    var isLoadingOrphans = false

    var isWorking = false
    var showUninstallConfirmation = false
    var showResults = false
    var lastResults: [DeletionResult] = []
    var lastFreedBytes: Int64 = 0
    var runningAppWarning: String?

    private var leftoverTask: Task<Void, Never>?

    // MARK: - Derived

    var filteredApps: [InstalledApp] {
        guard !searchText.isEmpty else { return apps }
        return apps.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || ($0.bundleID?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }

    var selectedApp: InstalledApp? {
        guard case .app(let id) = detail else { return nil }
        return apps.first { $0.id == id }
    }

    var selectedLeftovers: [LeftoverItem] {
        leftovers.filter { leftoverSelection.contains($0.id) }
    }

    var selectedOrphans: [LeftoverItem] {
        orphans.filter { orphanSelection.contains($0.id) }
    }

    var reclaimableSize: Int64 {
        let leftoverSize = selectedLeftovers.reduce(0) { $0 + $1.size }
        return (selectedApp.map { max($0.size, 0) } ?? 0) + leftoverSize
    }

    // MARK: - Loading

    func loadIfNeeded() {
        guard state == .idle else { return }
        state = .loading
        Task {
            apps = await AppInventoryService.installedApps()
            state = .loaded
            let snapshot = apps
            // Sizes stream in afterwards.
            Task.detached(priority: .utility) {
                await AppInventoryService.computeSizes(for: snapshot) { id, size in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        if let index = self.apps.firstIndex(where: { $0.id == id }) {
                            self.apps[index].size = size
                        }
                    }
                }
            }
        }
    }

    func select(_ newDetail: Detail?) {
        detail = newDetail
        runningAppWarning = nil
        switch newDetail {
        case .app:
            loadLeftoversForSelectedApp()
        case .orphans:
            loadOrphans()
        case nil:
            break
        }
    }

    private func loadLeftoversForSelectedApp() {
        leftoverTask?.cancel()
        leftovers = []
        leftoverSelection = []
        guard let app = selectedApp else { return }
        isLoadingLeftovers = true

        leftoverTask = Task {
            let engine = SafetyEngine.current()
            let found = await LeftoverFinder.findLeftovers(
                bundleID: app.bundleID,
                appName: app.name,
                engine: engine
            )
            guard !Task.isCancelled else { return }
            leftovers = found
            // Only confident matches are pre-selected; related/name matches
            // require an explicit checkbox.
            leftoverSelection = Set(
                found.filter { $0.matchTier == .exactBundleID && $0.risk < .risky }.map(\.id)
            )
            isLoadingLeftovers = false
        }
    }

    private func loadOrphans() {
        guard !isLoadingOrphans else { return }
        Task {
            await performOrphanScan()
        }
    }

    /// Awaitable orphan scan — used directly by Smart Scan.
    func performOrphanScan() async {
        guard !isLoadingOrphans else { return }
        isLoadingOrphans = true
        orphans = []
        orphanSelection = []

        // Orphan detection needs the installed-app set first.
        if state == .idle {
            state = .loading
            apps = await AppInventoryService.installedApps()
            state = .loaded
        } else {
            while state == .loading {
                try? await Task.sleep(for: .milliseconds(100))
            }
        }

        let engine = SafetyEngine.current()
        orphans = await LeftoverFinder.findOrphans(installedApps: apps, engine: engine)
        isLoadingOrphans = false
    }

    // MARK: - Actions

    func toggleLeftover(_ item: LeftoverItem) {
        toggle(item, in: &leftoverSelection)
    }

    func toggleOrphan(_ item: LeftoverItem) {
        toggle(item, in: &orphanSelection)
    }

    private func toggle(_ item: LeftoverItem, in selection: inout Set<UUID>) {
        if selection.contains(item.id) {
            selection.remove(item.id)
        } else if item.risk < .forbidden {
            selection.insert(item.id)
        }
    }

    /// Trash the app bundle plus the checked leftovers. Trash-only by design.
    func uninstallSelectedApp(allowRisky: Bool) {
        guard let app = selectedApp, !app.isSystemApp, !isWorking else { return }

        // A running app can't be cleanly removed.
        if let bundleID = app.bundleID,
           !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty {
            runningAppWarning = "\(app.name) is running. Quit it before uninstalling."
            return
        }

        isWorking = true
        var payload: [(url: URL, suggestedRisk: RiskLevel)] =
            [(url: app.bundleURL, suggestedRisk: .review)]
        payload += selectedLeftovers.map { (url: $0.url, suggestedRisk: $0.risk) }
        let sizesByURL = Dictionary(
            ([(app.bundleURL, max(app.size, 0))] + selectedLeftovers.map { ($0.url, $0.size) }),
            uniquingKeysWith: { first, _ in first }
        )

        Task {
            let results = await DeletionService.validateAndDelete(
                items: payload,
                mode: .trash,
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )
            let succeeded = Set(results.filter(\.success).map(\.url))
            lastFreedBytes = succeeded.reduce(0) { $0 + (sizesByURL[$1] ?? 0) }
            if succeeded.contains(app.bundleURL) {
                apps.removeAll { $0.id == app.id }
                detail = nil
                leftovers = []
                leftoverSelection = []
            } else {
                leftovers.removeAll { succeeded.contains($0.url) }
                leftoverSelection = Set(leftovers.map(\.id)).intersection(leftoverSelection)
            }
            lastResults = results
            isWorking = false
            showResults = true
        }
    }

    func removeSelectedOrphans(allowRisky: Bool) {
        let items = selectedOrphans
        guard !items.isEmpty, !isWorking else { return }
        isWorking = true
        let payload = items.map { (url: $0.url, suggestedRisk: $0.risk) }
        let sizesByURL = Dictionary(
            items.map { ($0.url, $0.size) }, uniquingKeysWith: { first, _ in first }
        )

        Task {
            let results = await DeletionService.validateAndDelete(
                items: payload,
                mode: .trash,
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )
            let succeeded = Set(results.filter(\.success).map(\.url))
            lastFreedBytes = succeeded.reduce(0) { $0 + (sizesByURL[$1] ?? 0) }
            orphans.removeAll { succeeded.contains($0.url) }
            orphanSelection = Set(orphans.map(\.id)).intersection(orphanSelection)
            lastResults = results
            isWorking = false
            showResults = true
        }
    }
}
