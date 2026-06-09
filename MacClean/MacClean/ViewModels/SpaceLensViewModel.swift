import Foundation
import Observation

@Observable
@MainActor
final class SpaceLensViewModel {
    enum State: Equatable {
        case idle, indexing, ready
    }

    enum RootChoice: String, CaseIterable, Identifiable {
        case home = "Home Folder"
        case volume = "Startup Disk"
        var id: String { rawValue }

        var url: URL {
            switch self {
            case .home: FileManager.default.homeDirectoryForCurrentUser
            case .volume: URL(fileURLWithPath: "/")
            }
        }
    }

    var state: State = .idle
    var rootChoice: RootChoice = .home
    var rootNode: DirNode?
    /// Drill path; last entry is what the treemap shows.
    var drillStack: [DirNode] = []
    var selectedNode: DirNode?
    var directoriesIndexed = 0
    var indexedAt: Date?
    var indexError: String?
    var isDeleting = false
    var needsRescan = false
    var lastResults: [DeletionResult] = []
    var lastFreedBytes: Int64 = 0
    var showResults = false

    private var indexTask: Task<Void, Never>?

    var currentNode: DirNode? { drillStack.last }

    // MARK: - Indexing

    func startIndex() {
        indexTask?.cancel()
        state = .indexing
        rootNode = nil
        drillStack = []
        selectedNode = nil
        directoriesIndexed = 0
        indexError = nil
        needsRescan = false
        let root = rootChoice.url

        indexTask = Task {
            do {
                let index = try await DiskIndexService.shared.index(root: root) { [weak self] count in
                    Task { @MainActor [weak self] in
                        self?.directoriesIndexed = count
                    }
                }
                rootNode = index.root
                drillStack = [index.root]
                indexedAt = index.builtAt
                state = .ready
            } catch is CancellationError {
                state = rootNode == nil ? .idle : .ready
            } catch {
                indexError = error.localizedDescription
                state = .idle
            }
        }
    }

    func cancelIndex() {
        indexTask?.cancel()
    }

    // MARK: - Navigation

    func drill(into node: DirNode) {
        guard node.isDirectory, !node.children.isEmpty else { return }
        drillStack.append(node)
        selectedNode = nil
    }

    func drillTo(depth: Int) {
        guard depth >= 0, depth < drillStack.count else { return }
        drillStack = Array(drillStack.prefix(depth + 1))
        selectedNode = nil
    }

    func select(_ node: DirNode) {
        selectedNode = node
    }

    // MARK: - Deletion

    /// What the safety engine says about deleting this node right now.
    func risk(for node: DirNode) -> RiskLevel {
        SafetyEngine.current().classify(node.url, suggested: .review)
    }

    func trashSelected() {
        guard let node = selectedNode, !node.isSyntheticOther, !isDeleting else { return }
        isDeleting = true

        Task {
            let results = await DeletionService.validateAndDelete(
                items: [(url: node.url, suggestedRisk: .review)],
                mode: .trash,
                engine: SafetyEngine.current(),
                allowRisky: false
            )
            lastResults = results
            isDeleting = false
            if results.first?.success == true {
                lastFreedBytes = node.size
                selectedNode = nil
                // The immutable tree is now stale; offer a rescan instead of
                // surgically patching sizes up the ancestor chain.
                needsRescan = true
                await DiskIndexService.shared.invalidate()
            }
            showResults = true
        }
    }
}
