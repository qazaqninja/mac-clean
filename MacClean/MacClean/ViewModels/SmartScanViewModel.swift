import Foundation
import Observation

/// One-click scan across System Junk, Duplicates (quick mode), and orphaned
/// leftovers. Feeds the module view models directly, so drilling into a
/// module shows exactly the same results.
@Observable
@MainActor
final class SmartScanViewModel {
    enum State: Equatable {
        case idle, scanning, completed
    }

    enum ModuleState: Equatable {
        case pending, running, done
    }

    struct ModuleSummary: Identifiable {
        let module: AppModule
        let headline: String
        let detail: String

        var id: String { module.id }
    }

    var state: State = .idle
    var moduleStates: [AppModule: ModuleState] = [:]
    var showCleanConfirmation = false

    private let systemJunk: SystemJunkViewModel
    private let duplicates: DuplicatesViewModel
    private let uninstaller: UninstallerViewModel

    init(
        systemJunk: SystemJunkViewModel,
        duplicates: DuplicatesViewModel,
        uninstaller: UninstallerViewModel
    ) {
        self.systemJunk = systemJunk
        self.duplicates = duplicates
        self.uninstaller = uninstaller
    }

    // MARK: - Derived

    var safeJunkItems: [JunkItem] {
        systemJunk.allItems.filter { $0.risk == .safe }
    }

    var safeBytes: Int64 {
        safeJunkItems.reduce(0) { $0 + $1.size }
    }

    var isCleaning: Bool { systemJunk.isCleaning }
    var cleanResults: [DeletionResult] { systemJunk.lastResults }
    var cleanFreedBytes: Int64 { systemJunk.lastFreedBytes }
    var showCleanResults: Bool {
        get { systemJunk.showResults }
        set { systemJunk.showResults = newValue }
    }

    var summaries: [ModuleSummary] {
        var result: [ModuleSummary] = []

        result.append(ModuleSummary(
            module: .systemJunk,
            headline: SizeFormatter.shared.format(bytes: systemJunk.totalSize),
            detail: "\(SizeFormatter.shared.format(bytes: safeBytes)) verified safe to clean"
        ))

        result.append(ModuleSummary(
            module: .duplicates,
            headline: SizeFormatter.shared.format(bytes: duplicates.totalWasted),
            detail: duplicates.groups.isEmpty
                ? "No duplicates in Downloads or Desktop"
                : "\(duplicates.groups.count) duplicate sets — review to remove"
        ))

        let orphanSize = uninstaller.orphans.reduce(Int64(0)) { $0 + $1.size }
        result.append(ModuleSummary(
            module: .uninstaller,
            headline: SizeFormatter.shared.format(bytes: orphanSize),
            detail: uninstaller.orphans.isEmpty
                ? "No leftovers from deleted apps"
                : "\(uninstaller.orphans.count) orphaned leftovers — review to remove"
        ))

        return result
    }

    // MARK: - Scanning

    func startScan() {
        guard state != .scanning else { return }
        state = .scanning
        moduleStates = [.systemJunk: .running, .duplicates: .running, .uninstaller: .running]

        Task {
            async let junk: Void = runJunk()
            async let dups: Void = runDuplicates()
            async let orphans: Void = runOrphans()
            _ = await (junk, dups, orphans)
            state = .completed
        }
    }

    private func runJunk() async {
        await systemJunk.performScan()
        moduleStates[.systemJunk] = .done
    }

    private func runDuplicates() async {
        let home = FileManager.default.homeDirectoryForCurrentUser
        await duplicates.performScan(roots: [
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Desktop"),
        ])
        moduleStates[.duplicates] = .done
    }

    private func runOrphans() async {
        await uninstaller.performOrphanScan()
        moduleStates[.uninstaller] = .done
    }

    // MARK: - Cleaning

    /// Removes only items the safety engine independently verified as safe.
    func cleanSafeItems() {
        systemJunk.selection = Set(safeJunkItems.map(\.id))
        systemJunk.clean(allowRisky: false)
    }
}
