import Foundation
import Observation

enum ScanState: Equatable {
    case idle
    case scanning
    case completed
}

struct DeletionSummary {
    let totalCount: Int
    let successCount: Int
    let failures: [(path: String, error: String)]
}

/// View model of the Large & Old Files module (the original scanner).
@Observable
@MainActor
final class LargeFilesViewModel {
    var items: [FileItem] = []
    var scanState: ScanState = .idle
    var progress: ScanProgress?
    var configuration = ScanConfiguration()

    var searchText: String = ""
    var selectedCategory: CleanupCategory?
    var kindFilter: FileKind?
    var ageFilter: AgeFilter = .any
    var sortOrder: SortOrder = .sizeDescending
    var deletionMode: DeletionMode = .trash
    var showDeleteConfirmation: Bool = false
    var deletionResults: [DeletionResult] = []

    var skippedDirectories: Int = 0
    var scanError: String? = nil
    var showDeletionResults: Bool = false
    var lastDeletionSummary: DeletionSummary? = nil
    var isDeleting = false
    /// True when a Space Lens index exists that can answer instantly.
    var indexAvailable = false

    private var scanTask: Task<Void, Never>?
    private let scanner = FileScanner()

    enum SortOrder {
        case sizeDescending
        case sizeAscending
        case nameAscending
        case dateDescending
    }

    // MARK: - Computed Properties

    var filteredItems: [FileItem] {
        var result = items

        if let category = selectedCategory {
            result = result.filter { $0.category == category }
        }

        if let kind = kindFilter {
            result = result.filter { $0.fileKind == kind }
        }

        if let cutoff = ageFilter.cutoff {
            result = result.filter { ($0.modificationDate ?? .distantFuture) < cutoff }
        }

        if !searchText.isEmpty {
            result = result.filter { $0.path.localizedCaseInsensitiveContains(searchText) }
        }

        switch sortOrder {
        case .sizeDescending:
            result.sort { $0.size > $1.size }
        case .sizeAscending:
            result.sort { $0.size < $1.size }
        case .nameAscending:
            result.sort { $0.path.localizedCompare($1.path) == .orderedAscending }
        case .dateDescending:
            result.sort { ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast) }
        }

        return result
    }

    var selectedItems: [FileItem] {
        items.filter(\.isSelected)
    }

    var totalSelectedSize: Int64 {
        selectedItems.reduce(0) { $0 + $1.size }
    }

    var allSelected: Bool {
        get { !filteredItems.isEmpty && filteredItems.allSatisfy(\.isSelected) }
        set { filteredItems.forEach { $0.isSelected = newValue } }
    }

    var categorySummary: [(category: CleanupCategory, count: Int, size: Int64)] {
        CleanupCategory.allCases.compactMap { category in
            let matching = items.filter { $0.category == category }
            guard !matching.isEmpty else { return nil }
            let size = matching.reduce(0 as Int64) { $0 + $1.size }
            return (category: category, count: matching.count, size: size)
        }
    }

    var totalSize: Int64 {
        items.reduce(0) { $0 + $1.size }
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        items.removeAll()
        scanState = .scanning
        progress = nil
        scanError = nil
        skippedDirectories = 0

        scanTask = Task {
            do {
                let result = try await scanner.scan(
                    configuration: configuration,
                    onItem: { [weak self] item in
                        Task { @MainActor in
                            self?.items.append(item)
                        }
                    },
                    onProgress: { [weak self] prog in
                        Task { @MainActor in
                            self?.progress = prog
                        }
                    }
                )
                skippedDirectories = result.skippedPaths
                scanState = .completed
            } catch is CancellationError {
                scanState = .completed
            } catch {
                scanError = error.localizedDescription
                scanState = .completed
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanState = .completed
    }

    func checkIndexAvailability() {
        Task {
            indexAvailable = await DiskIndexService.shared.lastIndex != nil
        }
    }

    /// Fast path: reuse the big-file list collected by the last Space Lens
    /// index instead of re-walking the disk.
    func loadFromIndex() {
        scanTask?.cancel()
        scanState = .scanning
        items.removeAll()
        scanError = nil
        skippedDirectories = 0

        scanTask = Task {
            guard let index = await DiskIndexService.shared.lastIndex else {
                scanState = .idle
                indexAvailable = false
                return
            }
            let threshold = configuration.minimumSizeBytes
            let engine = SafetyEngine.current()
            let loaded: [FileItem] = index.largeFiles
                .filter { $0.size >= threshold }
                .map { file in
                    FileItem(
                        url: file.url,
                        size: file.size,
                        category: CategoryDetector.detect(url: file.url),
                        isDirectory: false,
                        modificationDate: file.modificationDate,
                        riskLevel: engine.classify(file.url, suggested: .review)
                    )
                }
            items = loaded
            scanState = .completed
        }
    }

    // MARK: - Deletion

    func deleteSelected(allowRisky: Bool = false) {
        let toDelete = selectedItems
        guard !toDelete.isEmpty, !isDeleting else { return }
        isDeleting = true
        let payload = toDelete.map { (url: $0.url, suggestedRisk: $0.riskLevel) }
        let mode = deletionMode

        Task {
            let results = await DeletionService.validateAndDelete(
                items: payload,
                mode: mode,
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )
            finishDeletion(results: results, requestedCount: toDelete.count)
        }
    }

    func deleteSingle(_ item: FileItem, allowRisky: Bool = false) {
        guard !isDeleting else { return }
        isDeleting = true
        let mode = deletionMode

        Task {
            let results = await DeletionService.validateAndDelete(
                items: [(url: item.url, suggestedRisk: item.riskLevel)],
                mode: mode,
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )
            finishDeletion(results: results, requestedCount: 1)
        }
    }

    private func finishDeletion(results: [DeletionResult], requestedCount: Int) {
        deletionResults = results
        let successURLs = Set(results.filter(\.success).map(\.url))
        items.removeAll { successURLs.contains($0.url) }

        let failures = results.filter { !$0.success }.map {
            (path: $0.url.path(percentEncoded: false), error: $0.error ?? "Unknown error")
        }
        lastDeletionSummary = DeletionSummary(
            totalCount: requestedCount,
            successCount: requestedCount - failures.count,
            failures: failures
        )
        isDeleting = false
        if !failures.isEmpty {
            showDeletionResults = true
        }
    }

    func toggleSelectAll() {
        let newValue = !allSelected
        filteredItems.forEach { $0.isSelected = newValue }
    }
}
