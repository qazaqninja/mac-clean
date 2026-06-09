import Foundation

/// Builds the directory-size tree behind Space Lens, and caches the flat list
/// of big files met along the way for the Large & Old Files module.
///
/// Parallelism: the root's immediate child directories are indexed
/// concurrently (disk-bound, capped); each subtree itself is walked
/// sequentially with plain recursion.
actor DiskIndexService {
    static let shared = DiskIndexService()

    struct Index: Sendable {
        let root: DirNode
        let rootPath: String
        let builtAt: Date
        let largeFiles: [ScannedFile]
    }

    private(set) var lastIndex: Index?

    /// Tuning knobs. Children beyond `maxChildrenPerDirectory` (by size) and
    /// anything smaller than `collapseThresholdBytes` roll up into "Other".
    private let maxChildrenPerDirectory = 60
    private let collapseThresholdBytes: Int64 = 1_000_000
    private let largeFileThresholdBytes: Int64 = 10_000_000
    private let maxDepth = 16

    /// Subtrees skipped when indexing the volume root: firmlink duplicates
    /// (indexing them would double-count) and virtual filesystems.
    private static let rootSkipPaths: Set<String> = [
        "/System/Volumes", "/Volumes", "/dev", "/private/var/vm", "/Network",
    ]

    func invalidate() {
        lastIndex = nil
    }

    func index(
        root: URL,
        onProgress: @Sendable @escaping (_ directoriesIndexed: Int) -> Void
    ) async throws -> Index {
        let counter = ProgressCounter(onProgress: onProgress)
        let rootPath = root.path(percentEncoded: false).removingTrailingSlash

        // Fan out over the root's immediate children.
        let childURLs = root.shallowChildren()
        var childEntries: [(url: URL, isDirectory: Bool)] = []
        for child in childURLs {
            let path = child.path(percentEncoded: false).removingTrailingSlash
            guard !Self.rootSkipPaths.contains(path) else { continue }
            let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard values?.isSymbolicLink != true else { continue }
            childEntries.append((child, values?.isDirectory ?? false))
        }

        let results = try await withThrowingTaskGroup(
            of: (DirNode, [ScannedFile]).self
        ) { group -> [(DirNode, [ScannedFile])] in
            var iterator = childEntries.makeIterator()
            var running = 0
            var collected: [(DirNode, [ScannedFile])] = []

            func addNext() {
                guard let (url, isDirectory) = iterator.next() else { return }
                running += 1
                group.addTask { [self] in
                    try await buildNode(at: url, isDirectory: isDirectory, depth: 1, counter: counter)
                }
            }

            let width = min(8, max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
            for _ in 0..<width { addNext() }
            while running > 0 {
                if let result = try await group.next() {
                    running -= 1
                    collected.append(result)
                    addNext()
                }
            }
            return collected
        }

        var children = results.map(\.0)
        var largeFiles = results.flatMap(\.1)
        children.sort { $0.size > $1.size }
        largeFiles.sort { $0.size > $1.size }

        let rootNode = DirNode(
            name: root.lastPathComponent.isEmpty ? rootPath : root.lastPathComponent,
            path: rootPath,
            size: children.reduce(0) { $0 + $1.size },
            isDirectory: true,
            children: collapse(children)
        )

        let index = Index(
            root: rootNode,
            rootPath: rootPath,
            builtAt: Date(),
            largeFiles: largeFiles
        )
        lastIndex = index
        return index
    }

    // MARK: - Recursive build

    // nonisolated: the subtree walks must run on the global executor in
    // parallel, not serialize through this actor.
    private nonisolated func buildNode(
        at url: URL,
        isDirectory: Bool,
        depth: Int,
        counter: ProgressCounter
    ) async throws -> (DirNode, [ScannedFile]) {
        try Task.checkCancellation()
        let path = url.path(percentEncoded: false)

        if !isDirectory {
            let values = try? url.resourceValues(forKeys: [
                .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .contentModificationDateKey,
            ])
            let size = Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
            let node = DirNode(
                name: url.lastPathComponent, path: path, size: size, isDirectory: false
            )
            let large: [ScannedFile] = size >= largeFileThresholdBytes
                ? [ScannedFile(url: url, size: size, modificationDate: values?.contentModificationDate)]
                : []
            return (node, large)
        }

        await counter.increment()

        // Depth cap: treat as an opaque blob with the full subtree size.
        if depth >= maxDepth {
            let node = DirNode(
                name: url.lastPathComponent, path: path,
                size: url.allocatedSize(), isDirectory: true
            )
            return (node, [])
        }

        var children: [DirNode] = []
        var largeFiles: [ScannedFile] = []

        for child in url.shallowChildren() {
            try Task.checkCancellation()
            let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard values?.isSymbolicLink != true else { continue }
            let (node, large) = try await buildNode(
                at: child,
                isDirectory: values?.isDirectory ?? false,
                depth: depth + 1,
                counter: counter
            )
            children.append(node)
            largeFiles.append(contentsOf: large)
        }

        children.sort { $0.size > $1.size }
        let node = DirNode(
            name: url.lastPathComponent,
            path: path,
            size: children.reduce(0) { $0 + $1.size },
            isDirectory: true,
            children: collapse(children)
        )
        return (node, largeFiles)
    }

    /// Bound memory: keep the biggest children, roll the tail into "Other".
    private nonisolated func collapse(_ children: [DirNode]) -> [DirNode] {
        guard !children.isEmpty else { return [] }
        var kept: [DirNode] = []
        var otherSize: Int64 = 0
        var otherCount = 0

        for (index, child) in children.enumerated() {
            if index < maxChildrenPerDirectory && child.size >= collapseThresholdBytes {
                kept.append(child)
            } else {
                otherSize += child.size
                otherCount += 1
            }
        }

        if otherCount > 0 && otherSize > 0 {
            kept.append(DirNode(
                name: "Other (\(otherCount) items)",
                path: "",
                size: otherSize,
                isDirectory: false,
                isSyntheticOther: true
            ))
        }
        return kept
    }
}

/// Throttled progress relay shared by the concurrent subtree walks.
private actor ProgressCounter {
    private var count = 0
    private let onProgress: @Sendable (Int) -> Void

    init(onProgress: @Sendable @escaping (Int) -> Void) {
        self.onProgress = onProgress
    }

    func increment() {
        count += 1
        if count % 200 == 0 {
            onProgress(count)
        }
    }
}
