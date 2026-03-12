import Foundation

actor FileScanner {
    private static let protectedPrefixes = [
        "/System", "/usr", "/bin", "/sbin", "/private/var/db"
    ]

    private static let resourceKeys: Set<URLResourceKey> = [
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .isDirectoryKey,
        .contentModificationDateKey,
        .isSymbolicLinkKey
    ]

    func scan(
        configuration: ScanConfiguration,
        onItem: @Sendable @escaping (FileItem) -> Void,
        onProgress: @Sendable @escaping (ScanProgress) -> Void
    ) async throws {
        var filesScanned = 0
        var totalSize: Int64 = 0

        for scanPath in configuration.scanPaths {
            guard let enumerator = FileManager.default.enumerator(
                at: scanPath,
                includingPropertiesForKeys: Array(Self.resourceKeys),
                options: configuration.includeHiddenFiles ? [] : [.skipsHiddenFiles],
                errorHandler: { _, _ in true } // skip errors, continue scanning
            ) else { continue }

            for case let fileURL as URL in enumerator {
                try Task.checkCancellation()

                let path = fileURL.path(percentEncoded: false)

                // Skip system-protected paths
                if configuration.skipSystemProtected,
                   Self.protectedPrefixes.contains(where: { path.hasPrefix($0) }) {
                    enumerator.skipDescendants()
                    continue
                }

                guard let resourceValues = try? fileURL.resourceValues(
                    forKeys: Self.resourceKeys
                ) else { continue }

                // Skip symlinks
                if resourceValues.isSymbolicLink == true { continue }

                let isDirectory = resourceValues.isDirectory ?? false
                let size = Int64(resourceValues.totalFileAllocatedSize
                    ?? resourceValues.fileAllocatedSize ?? 0)

                // For directories, we report them if they match developer markers
                // (like node_modules as a whole); for files, check size threshold
                if isDirectory {
                    let lastComponent = fileURL.lastPathComponent
                    let isDeveloperDir = CategoryDetector.developerMarkerDirectories.contains(lastComponent)
                    if isDeveloperDir {
                        // Calculate total directory size
                        let dirSize = Self.directorySize(at: fileURL)
                        if dirSize >= configuration.minimumSizeBytes {
                            let category = CategoryDetector.detect(url: fileURL)
                            let item = FileItem(
                                url: fileURL,
                                size: dirSize,
                                category: category,
                                isDirectory: true,
                                modificationDate: resourceValues.contentModificationDate
                            )
                            onItem(item)
                            totalSize += dirSize
                        }
                        enumerator.skipDescendants()
                        continue
                    }
                } else {
                    if size >= configuration.minimumSizeBytes {
                        let category = CategoryDetector.detect(url: fileURL)
                        let item = FileItem(
                            url: fileURL,
                            size: size,
                            category: category,
                            isDirectory: false,
                            modificationDate: resourceValues.contentModificationDate
                        )
                        onItem(item)
                        totalSize += size
                    }
                }

                filesScanned += 1
                if filesScanned % 500 == 0 {
                    onProgress(ScanProgress(
                        filesScanned: filesScanned,
                        totalSizeFound: totalSize,
                        currentPath: path
                    ))
                }
            }
        }

        onProgress(ScanProgress(
            filesScanned: filesScanned,
            totalSizeFound: totalSize,
            currentPath: "Scan complete"
        ))
    }

    private static func directorySize(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey],
            options: [],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey]) {
                total += Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
            }
        }
        return total
    }
}

struct ScanProgress: Sendable {
    let filesScanned: Int
    let totalSizeFound: Int64
    let currentPath: String
}
