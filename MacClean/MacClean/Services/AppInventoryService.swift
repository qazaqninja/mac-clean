import Foundation

/// Enumerates installed applications and computes their sizes.
enum AppInventoryService {
    private static let searchDirectories = [
        "/Applications",
        "/Applications/Utilities",
        NSHomeDirectory() + "/Applications",
        "/System/Applications",
    ]

    /// Fast listing (no sizes — those stream in via `computeSizes`).
    static func installedApps() async -> [InstalledApp] {
        var apps: [InstalledApp] = []
        for directory in searchDirectories {
            let dirURL = URL(fileURLWithPath: directory)
            let isSystem = directory.hasPrefix("/System")
            for child in dirURL.shallowChildren() where child.pathExtension == "app" {
                let bundle = Bundle(url: child)
                let info = bundle?.infoDictionary
                let name = (info?["CFBundleDisplayName"] as? String)
                    ?? (info?["CFBundleName"] as? String)
                    ?? child.deletingPathExtension().lastPathComponent
                apps.append(InstalledApp(
                    bundleURL: child,
                    path: child.path(percentEncoded: false),
                    bundleID: bundle?.bundleIdentifier,
                    name: name,
                    version: info?["CFBundleShortVersionString"] as? String,
                    size: -1,
                    isSystemApp: isSystem
                ))
            }
        }
        return apps.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    /// Walks each bundle concurrently and reports sizes as they arrive.
    static func computeSizes(
        for apps: [InstalledApp],
        onUpdate: @Sendable @escaping (_ appID: String, _ size: Int64) -> Void
    ) async {
        await withTaskGroup(of: Void.self) { group in
            var iterator = apps.makeIterator()
            var running = 0
            func addNext(_ group: inout TaskGroup<Void>) {
                guard let app = iterator.next() else { return }
                running += 1
                group.addTask {
                    let size = app.bundleURL.allocatedSize()
                    onUpdate(app.id, size)
                }
            }
            // Cap concurrency: the walks are disk-bound.
            for _ in 0..<4 { addNext(&group) }
            while running > 0 {
                _ = await group.next()
                running -= 1
                addNext(&group)
            }
        }
    }
}
