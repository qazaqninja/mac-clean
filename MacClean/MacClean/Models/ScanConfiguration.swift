import Foundation

struct ScanConfiguration {
    var minimumSizeBytes: Int64 = 100 * 1024 * 1024 // 100 MB
    var scanPaths: [URL] = [FileManager.default.homeDirectoryForCurrentUser]
    var includeHiddenFiles: Bool = true
    var skipSystemProtected: Bool = true
}
