import CryptoKit
import Foundation

/// Three-stage duplicate detection:
/// 1. Bucket by file size (discards ~95% of candidates instantly).
/// 2. Re-bucket survivors by a SHA-256 of their first megabyte.
/// 3. Full streaming SHA-256, hashed concurrently (disk-bound, capped at 4).
///
/// Hardlinked paths (same device + inode) are not duplicates and are dropped
/// before any hashing. Equal full hashes at equal size are treated as equal
/// content — no byte-compare needed at SHA-256 collision odds.
enum DuplicateFinder {
    struct Configuration: Sendable {
        var roots: [URL]
        var minimumSizeBytes: Int64 = 1_000_000

        static func defaultRoots() -> [URL] {
            let home = FileManager.default.homeDirectoryForCurrentUser
            return ["Documents", "Downloads", "Desktop", "Pictures", "Movies"]
                .map { home.appendingPathComponent($0) }
        }
    }

    static func findDuplicates(
        configuration: Configuration,
        onProgress: @Sendable @escaping (String) -> Void
    ) async throws -> [DuplicateGroup] {
        // Stage 1 — size buckets.
        onProgress("Collecting files…")
        var bySize: [Int64: [URL]] = [:]
        var collected = 0

        for root in configuration.roots {
            guard let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
                // Package descendants stay out: never offer duplicates from
                // inside Photos libraries or app bundles.
                options: [.skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }

            for case let url as URL in enumerator {
                try Task.checkCancellation()
                guard let values = try? url.resourceValues(
                    forKeys: [.isRegularFileKey, .fileSizeKey]
                ), values.isRegularFile == true else { continue }
                let size = Int64(values.fileSize ?? 0)
                guard size >= configuration.minimumSizeBytes else { continue }
                bySize[size, default: []].append(url)
                collected += 1
                if collected % 2000 == 0 {
                    onProgress("Collecting files… \(collected)")
                }
            }
        }

        let sizeBuckets = bySize.filter { $0.value.count >= 2 }

        // Stage 2 — partial hash (first 1 MB), after hardlink dedupe.
        struct PartialKey: Hashable { let size: Int64; let hash: String }
        var byPartial: [PartialKey: [URL]] = [:]
        let partialTotal = sizeBuckets.values.reduce(0) { $0 + $1.count }
        var partialDone = 0

        for (size, urls) in sizeBuckets {
            var seenNodes = Set<FileNode>()
            for url in urls {
                try Task.checkCancellation()
                partialDone += 1
                if partialDone % 50 == 0 {
                    onProgress("Comparing candidates… \(partialDone)/\(partialTotal)")
                }
                if let node = fileNode(of: url), !seenNodes.insert(node).inserted {
                    continue  // hardlink to something already in the bucket
                }
                guard let hash = try? contentHash(of: url, limitBytes: 1_048_576) else {
                    continue
                }
                byPartial[PartialKey(size: size, hash: hash), default: []].append(url)
            }
        }

        let partialBuckets = byPartial.filter { $0.value.count >= 2 }

        // Stage 3 — full hash, concurrent.
        struct FullKey: Hashable { let size: Int64; let hash: String }
        let fullCandidates: [(Int64, URL)] = partialBuckets.flatMap { key, urls in
            urls.map { (key.size, $0) }
        }
        let fullTotal = fullCandidates.count

        let hashed: [(Int64, URL, String)] = try await withThrowingTaskGroup(
            of: (Int64, URL, String)?.self
        ) { group in
            var iterator = fullCandidates.makeIterator()
            var running = 0
            var done = 0
            var results: [(Int64, URL, String)] = []

            func addNext() {
                guard let (size, url) = iterator.next() else { return }
                running += 1
                group.addTask {
                    try Task.checkCancellation()
                    guard let hash = try? contentHash(of: url, limitBytes: nil) else {
                        return nil
                    }
                    return (size, url, hash)
                }
            }

            for _ in 0..<4 { addNext() }
            while running > 0 {
                if let result = try await group.next() {
                    running -= 1
                    done += 1
                    if done % 10 == 0 {
                        onProgress("Verifying duplicates… \(done)/\(fullTotal)")
                    }
                    if let result { results.append(result) }
                    addNext()
                }
            }
            return results
        }

        var byFull: [FullKey: [URL]] = [:]
        for (size, url, hash) in hashed {
            byFull[FullKey(size: size, hash: hash), default: []].append(url)
        }

        // Assemble groups.
        let groups: [DuplicateGroup] = byFull.compactMap { key, urls in
            guard urls.count >= 2 else { return nil }
            let members = urls.map { url in
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
                return DuplicateMember(url: url, modificationDate: values?.contentModificationDate)
            }
            return DuplicateGroup(hash: key.hash, fileSize: key.size, members: members)
        }

        return groups.sorted { $0.wastedBytes > $1.wastedBytes }
    }

    // MARK: - Hashing

    private static func contentHash(of url: URL, limitBytes: Int64?) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        var remaining = limitBytes ?? Int64.max
        while remaining > 0 {
            let chunkSize = Int(min(4_194_304, remaining))
            let data = try autoreleasepool {
                try handle.read(upToCount: chunkSize)
            }
            guard let data, !data.isEmpty else { break }
            hasher.update(data: data)
            remaining -= Int64(data.count)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Hardlinks

    private struct FileNode: Hashable {
        let device: Int
        let inode: Int
    }

    private static func fileNode(of url: URL) -> FileNode? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let device = (attrs[.systemNumber] as? NSNumber)?.intValue,
              let inode = (attrs[.systemFileNumber] as? NSNumber)?.intValue else {
            return nil
        }
        return FileNode(device: device, inode: inode)
    }
}
