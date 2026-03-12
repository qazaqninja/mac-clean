import Foundation
import Observation
import SwiftUI

enum ScanState: Equatable {
    case idle
    case scanning
    case completed
}

@Observable
@MainActor
final class ScannerViewModel {
    var items: [FileItem] = []
    var scanState: ScanState = .idle
    var progress: ScanProgress?
    var configuration = ScanConfiguration()
    var hasFullDiskAccess: Bool = false

    var searchText: String = ""
    var selectedCategory: CleanupCategory?
    var sortOrder: SortOrder = .sizeDescending
    var deletionMode: DeletionMode = .trash
    var showPermissionAlert: Bool = false
    var showDeleteConfirmation: Bool = false
    var deletionResults: [DeletionResult] = []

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

    // MARK: - Actions

    func checkPermissions() {
        hasFullDiskAccess = PermissionChecker.hasFullDiskAccess()
        if !hasFullDiskAccess {
            showPermissionAlert = true
        }
    }

    func startScan() {
        scanTask?.cancel()
        items.removeAll()
        scanState = .scanning
        progress = nil

        scanTask = Task {
            do {
                try await scanner.scan(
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
                scanState = .completed
            } catch is CancellationError {
                scanState = .completed
            } catch {
                scanState = .completed
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanState = .completed
    }

    func deleteSelected() {
        let toDelete = selectedItems
        guard !toDelete.isEmpty else { return }
        deletionResults = DeletionService.delete(items: toDelete, mode: deletionMode)
        let successURLs = Set(deletionResults.filter(\.success).map(\.url))
        items.removeAll { successURLs.contains($0.url) }
    }

    func deleteSingle(_ item: FileItem) {
        let results = DeletionService.delete(items: [item], mode: deletionMode)
        if results.first?.success == true {
            items.removeAll { $0.id == item.id }
        }
        deletionResults = results
    }

    func toggleSelectAll() {
        let newValue = !allSelected
        filteredItems.forEach { $0.isSelected = newValue }
    }
}
