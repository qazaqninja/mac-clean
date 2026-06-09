import Foundation
import Observation

@Observable
@MainActor
final class SystemJunkViewModel {
    enum State: Equatable {
        case idle, scanning, completed
    }

    var state: State = .idle
    var groups: [JunkGroup] = []
    var selectedKind: JunkKind?
    /// Selected item ids. Selection lives here, not in the (Sendable) models.
    var selection: Set<UUID> = []
    var progressMessage: String = ""
    var scanError: String?
    var isCleaning = false
    var deletionMode: DeletionMode = .trash
    var showCleanConfirmation = false
    var showResults = false
    var lastResults: [DeletionResult] = []
    var lastFreedBytes: Int64 = 0

    private var scanTask: Task<Void, Never>?

    // MARK: - Derived

    var allItems: [JunkItem] { groups.flatMap(\.items) }
    var selectedItems: [JunkItem] { allItems.filter { selection.contains($0.id) } }
    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    var totalSize: Int64 { groups.reduce(0) { $0 + $1.totalSize } }
    var currentGroup: JunkGroup? { groups.first { $0.kind == selectedKind } }

    func selectedCount(in kind: JunkKind) -> Int {
        groups.first { $0.kind == kind }?.items.filter { selection.contains($0.id) }.count ?? 0
    }

    func isGroupFullySelected(_ kind: JunkKind) -> Bool {
        guard let group = groups.first(where: { $0.kind == kind }), !group.items.isEmpty else {
            return false
        }
        return group.items.allSatisfy { selection.contains($0.id) }
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        scanTask = Task {
            await performScan()
        }
    }

    /// Awaitable scan body — used directly by Smart Scan.
    func performScan() async {
        state = .scanning
        groups = []
        selection = []
        scanError = nil
        progressMessage = "Preparing…"

        do {
            let engine = SafetyEngine.current()
            var configuration = JunkScanner.Configuration()
            let configuredAge = UserDefaults.standard.integer(forKey: "oldDownloadsAgeDays")
            if configuredAge > 0 {
                configuration.oldDownloadsAgeDays = configuredAge
            }
            let found = try await JunkScanner.scan(
                configuration: configuration,
                engine: engine
            ) { [weak self] message in
                Task { @MainActor [weak self] in
                    self?.progressMessage = message
                }
            }
            groups = found
            // Auto-select only what the safety engine independently verified.
            selection = Set(found.flatMap(\.items).filter { $0.risk == .safe }.map(\.id))
            selectedKind = found.first?.kind
            state = .completed
        } catch is CancellationError {
            state = .idle
        } catch {
            scanError = error.localizedDescription
            state = .completed
        }
    }

    func cancelScan() {
        scanTask?.cancel()
    }

    // MARK: - Selection

    func toggleItem(_ item: JunkItem) {
        if selection.contains(item.id) {
            selection.remove(item.id)
        } else if item.risk < .forbidden {
            selection.insert(item.id)
        }
    }

    func toggleGroup(_ kind: JunkKind) {
        guard let group = groups.first(where: { $0.kind == kind }) else { return }
        if isGroupFullySelected(kind) {
            selection.subtract(group.items.map(\.id))
        } else {
            selection.formUnion(group.items.filter { $0.risk < .forbidden }.map(\.id))
        }
    }

    // MARK: - Cleaning

    func clean(allowRisky: Bool) {
        let items = selectedItems
        guard !items.isEmpty, !isCleaning else { return }
        isCleaning = true
        let payload = items.map { (url: $0.url, suggestedRisk: $0.risk) }
        let sizesByURL = Dictionary(
            items.map { ($0.url, $0.size) }, uniquingKeysWith: { first, _ in first }
        )
        let mode = deletionMode

        Task {
            let results = await DeletionService.validateAndDelete(
                items: payload,
                mode: mode,
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )

            let succeededURLs = Set(results.filter(\.success).map(\.url))
            lastFreedBytes = succeededURLs.reduce(0) { $0 + (sizesByURL[$1] ?? 0) }

            for index in groups.indices {
                groups[index].items.removeAll { succeededURLs.contains($0.url) }
            }
            groups.removeAll { $0.items.isEmpty }
            let remaining = Set(allItems.map(\.id))
            selection.formIntersection(remaining)
            if let kind = selectedKind, !groups.contains(where: { $0.kind == kind }) {
                selectedKind = groups.first?.kind
            }

            lastResults = results
            isCleaning = false
            showResults = true
        }
    }
}
