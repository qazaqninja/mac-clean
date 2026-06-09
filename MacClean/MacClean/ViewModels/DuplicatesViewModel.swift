import Foundation
import Observation

@Observable
@MainActor
final class DuplicatesViewModel {
    enum State: Equatable {
        case idle, scanning, completed
    }

    enum KeepPolicy: String, CaseIterable, Identifiable {
        case newest = "Keep Newest"
        case oldest = "Keep Oldest"
        var id: String { rawValue }
    }

    struct ScopeOption: Identifiable {
        let url: URL
        var isEnabled: Bool
        var id: String { url.path }
        var name: String { url.lastPathComponent }
    }

    var state: State = .idle
    var groups: [DuplicateGroup] = []
    /// Selected member ids. The invariant "≥1 member of every group stays
    /// unselected" is enforced here, not just in the UI.
    var selection: Set<UUID> = []
    var scopes: [ScopeOption] = DuplicateFinder.Configuration.defaultRoots().map {
        ScopeOption(url: $0, isEnabled: true)
    }
    var minimumSizeBytes: Int64 = 1_000_000
    var progressMessage = ""
    var scanError: String?
    var isCleaning = false
    var showCleanConfirmation = false
    var showResults = false
    var lastResults: [DeletionResult] = []
    var lastFreedBytes: Int64 = 0
    var previewURL: URL?

    private var scanTask: Task<Void, Never>?

    // MARK: - Derived

    var selectedMembers: [(group: DuplicateGroup, member: DuplicateMember)] {
        groups.flatMap { group in
            group.members
                .filter { selection.contains($0.id) }
                .map { (group, $0) }
        }
    }

    var selectedSize: Int64 {
        selectedMembers.reduce(0) { $0 + $1.group.fileSize }
    }

    var totalWasted: Int64 {
        groups.reduce(0) { $0 + $1.wastedBytes }
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        scanTask = Task {
            await performScan()
        }
    }

    /// Awaitable scan body. Smart Scan passes its own (quick) roots;
    /// the module UI uses the user-picked scopes.
    func performScan(roots: [URL]? = nil) async {
        let scanRoots = roots ?? scopes.filter(\.isEnabled).map(\.url)
        guard !scanRoots.isEmpty else { return }

        state = .scanning
        groups = []
        selection = []
        scanError = nil
        progressMessage = "Preparing…"

        var configuration = DuplicateFinder.Configuration(roots: scanRoots)
        configuration.minimumSizeBytes = minimumSizeBytes

        do {
            let found = try await DuplicateFinder.findDuplicates(
                configuration: configuration
            ) { [weak self] message in
                Task { @MainActor [weak self] in
                    self?.progressMessage = message
                }
            }
            groups = found
            smartSelect(.newest)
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

    /// Select every member except the one to keep, per group.
    func smartSelect(_ policy: KeepPolicy) {
        var newSelection: Set<UUID> = []
        for group in groups {
            let sorted = group.members.sorted {
                ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast)
            }
            let keep = policy == .newest ? sorted.first : sorted.last
            for member in group.members where member.id != keep?.id {
                newSelection.insert(member.id)
            }
        }
        selection = newSelection
    }

    func deselectAll() {
        selection = []
    }

    func toggleMember(_ member: DuplicateMember, in group: DuplicateGroup) {
        if selection.contains(member.id) {
            selection.remove(member.id)
        } else {
            // Never allow selecting all members of a group.
            let selectedInGroup = group.members.filter { selection.contains($0.id) }.count
            guard selectedInGroup < group.members.count - 1 else { return }
            selection.insert(member.id)
        }
    }

    func canSelect(_ member: DuplicateMember, in group: DuplicateGroup) -> Bool {
        if selection.contains(member.id) { return true }
        let selectedInGroup = group.members.filter { selection.contains($0.id) }.count
        return selectedInGroup < group.members.count - 1
    }

    // MARK: - Cleaning

    func clean(allowRisky: Bool) {
        let toDelete = selectedMembers
        guard !toDelete.isEmpty, !isCleaning else { return }
        isCleaning = true

        let payload = toDelete.map { (url: $0.member.url, suggestedRisk: RiskLevel.review) }
        let sizesByURL = Dictionary(
            toDelete.map { ($0.member.url, $0.group.fileSize) },
            uniquingKeysWith: { first, _ in first }
        )

        Task {
            let results = await DeletionService.validateAndDelete(
                items: payload,
                mode: .trash,  // user files: always recoverable
                engine: SafetyEngine.current(),
                allowRisky: allowRisky
            )

            let succeeded = Set(results.filter(\.success).map(\.url))
            lastFreedBytes = succeeded.reduce(0) { $0 + (sizesByURL[$1] ?? 0) }

            for index in groups.indices {
                groups[index].members.removeAll { succeeded.contains($0.url) }
            }
            groups.removeAll { $0.members.count < 2 }
            let remaining = Set(groups.flatMap(\.members).map(\.id))
            selection.formIntersection(remaining)

            lastResults = results
            isCleaning = false
            showResults = true
        }
    }
}
