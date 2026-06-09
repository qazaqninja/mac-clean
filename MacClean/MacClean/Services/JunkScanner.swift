import AppKit
import Foundation

/// Scans every System Junk category concurrently and returns populated groups.
/// Stateless: all knowledge lives in the per-kind rule functions.
enum JunkScanner {
    struct Configuration: Sendable {
        var oldDownloadsAgeDays: Int = 180
        /// Developer-junk folders smaller than this are noise; skip them.
        var minimumDeveloperJunkBytes: Int64 = 10_000_000
    }

    static func scan(
        configuration: Configuration = Configuration(),
        engine: SafetyEngine,
        onProgress: @Sendable @escaping (String) -> Void
    ) async throws -> [JunkGroup] {
        let groups = try await withThrowingTaskGroup(
            of: (JunkKind, [JunkItem]).self
        ) { group -> [JunkKind: [JunkItem]] in
            for kind in JunkKind.allCases {
                group.addTask {
                    onProgress("Scanning \(kind.displayName)…")
                    let items = try items(for: kind, configuration: configuration, engine: engine)
                    return (kind, items)
                }
            }

            var collected: [JunkKind: [JunkItem]] = [:]
            for try await (kind, items) in group {
                collected[kind] = items
            }
            return collected
        }

        return JunkKind.allCases.compactMap { kind in
            guard let items = groups[kind], !items.isEmpty else { return nil }
            return JunkGroup(kind: kind, items: items.sorted { $0.size > $1.size })
        }
    }

    // MARK: - Per-kind rules

    private static func items(
        for kind: JunkKind,
        configuration: Configuration,
        engine: SafetyEngine
    ) throws -> [JunkItem] {
        switch kind {
        case .appCaches: try appCaches(engine: engine)
        case .browserCaches: browserCaches(engine: engine)
        case .logs: logs(engine: engine)
        case .xcodeJunk: XcodeJunkScanner.scan(engine: engine)
        case .developerJunk: try developerJunk(configuration: configuration, engine: engine)
        case .trash: trash(engine: engine)
        case .mailAttachments: mailAttachments(engine: engine)
        case .oldDownloads: oldDownloads(configuration: configuration, engine: engine)
        case .brokenPreferences: brokenPreferences(engine: engine)
        }
    }

    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    /// Top-level cache dir names claimed by more specific rules; the generic
    /// app-cache rule must skip these to avoid double counting.
    private static let claimedCacheNames: Set<String> = [
        "com.apple.Safari", "Google", "Firefox", "company.thebrowser.Browser",
        "com.microsoft.edgemac", "Microsoft Edge", "BraveSoftware",
        "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
        "com.apple.dt.Xcode",
    ]

    private static func appCaches(engine: SafetyEngine) throws -> [JunkItem] {
        let cachesDir = home.appendingPathComponent("Library/Caches")
        var items: [JunkItem] = []

        for child in cachesDir.shallowChildren() {
            try Task.checkCancellation()
            let name = child.lastPathComponent
            guard !claimedCacheNames.contains(name) else { continue }

            let size = child.allocatedSize()
            guard size > 0 else { continue }

            let looksLikeBundleID = name.split(separator: ".").count >= 3 && !name.contains(" ")
            let label = looksLikeBundleID ? (appName(forBundleID: name) ?? name) : name
            items.append(JunkItem(
                url: child,
                size: size,
                label: label,
                detail: looksLikeBundleID && label != name ? name : nil,
                risk: engine.classify(child, suggested: .safe)
            ))
        }
        return items
    }

    // MARK: Browsers

    private struct BrowserSpec {
        let name: String
        let bundleID: String
        /// Cache locations relative to home.
        let cachePaths: [String]
        /// App Support root (relative to home) holding Chromium-style profile
        /// dirs with "Cache"/"Code Cache"/"GPUCache" subfolders, if any.
        let chromiumProfileRoot: String?
    }

    private static let browsers: [BrowserSpec] = [
        BrowserSpec(name: "Safari", bundleID: "com.apple.Safari",
                    cachePaths: ["Library/Caches/com.apple.Safari",
                                 "Library/Containers/com.apple.Safari/Data/Library/Caches/com.apple.Safari"],
                    chromiumProfileRoot: nil),
        BrowserSpec(name: "Google Chrome", bundleID: "com.google.Chrome",
                    cachePaths: ["Library/Caches/Google/Chrome"],
                    chromiumProfileRoot: "Library/Application Support/Google/Chrome"),
        BrowserSpec(name: "Firefox", bundleID: "org.mozilla.firefox",
                    cachePaths: ["Library/Caches/Firefox"],
                    chromiumProfileRoot: nil),
        BrowserSpec(name: "Arc", bundleID: "company.thebrowser.Browser",
                    cachePaths: ["Library/Caches/company.thebrowser.Browser"],
                    chromiumProfileRoot: "Library/Application Support/Arc/User Data"),
        BrowserSpec(name: "Microsoft Edge", bundleID: "com.microsoft.edgemac",
                    cachePaths: ["Library/Caches/com.microsoft.edgemac",
                                 "Library/Caches/Microsoft Edge"],
                    chromiumProfileRoot: "Library/Application Support/Microsoft Edge"),
        BrowserSpec(name: "Brave", bundleID: "com.brave.Browser",
                    cachePaths: ["Library/Caches/BraveSoftware"],
                    chromiumProfileRoot: "Library/Application Support/BraveSoftware/Brave-Browser"),
        BrowserSpec(name: "Opera", bundleID: "com.operasoftware.Opera",
                    cachePaths: ["Library/Caches/com.operasoftware.Opera"],
                    chromiumProfileRoot: "Library/Application Support/com.operasoftware.Opera"),
    ]

    private static func browserCaches(engine: SafetyEngine) -> [JunkItem] {
        var items: [JunkItem] = []

        for browser in browsers {
            let isRunning = !NSRunningApplication
                .runningApplications(withBundleIdentifier: browser.bundleID).isEmpty
            // Caches of a running browser are locked/actively rewritten —
            // the floor keeps them out of auto-select even though the path
            // itself is allowlisted.
            let floor: RiskLevel = isRunning ? .review : .safe
            let detail = isRunning ? "\(browser.name) is running — quit it before cleaning" : nil

            var urls = browser.cachePaths.map { home.appendingPathComponent($0) }
            if let root = browser.chromiumProfileRoot {
                urls += chromiumProfileCaches(under: home.appendingPathComponent(root))
            }

            for url in urls where FileManager.default.fileExists(atPath: url.path) {
                let size = url.allocatedSize()
                guard size > 0 else { continue }
                items.append(JunkItem(
                    url: url,
                    size: size,
                    label: "\(browser.name) — \(url.lastPathComponent)",
                    detail: detail,
                    risk: engine.classify(url, suggested: .safe, atLeast: floor)
                ))
            }
        }
        return items
    }

    /// Chromium keeps per-profile caches under Application Support, outside
    /// ~/Library/Caches: <root>/<profile>/{Cache, Code Cache, GPUCache}.
    private static func chromiumProfileCaches(under root: URL) -> [URL] {
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        var found: [URL] = []
        for profile in root.shallowChildren() where profile.hasDirectoryPath {
            for cacheName in ["Cache", "Code Cache", "GPUCache"] {
                let cache = profile.appendingPathComponent(cacheName)
                if FileManager.default.fileExists(atPath: cache.path) {
                    found.append(cache)
                }
            }
        }
        return found
    }

    // MARK: Logs

    private static func logs(engine: SafetyEngine) -> [JunkItem] {
        var items: [JunkItem] = []
        for dir in [home.appendingPathComponent("Library/Logs"),
                    URL(fileURLWithPath: "/Library/Logs")] {
            for child in dir.shallowChildren() {
                let size = child.allocatedSize()
                guard size > 0 else { continue }
                items.append(JunkItem(
                    url: child,
                    size: size,
                    label: child.lastPathComponent,
                    detail: dir.path(percentEncoded: false),
                    risk: engine.classify(child, suggested: .safe)
                ))
            }
        }
        return items
    }

    // MARK: Developer junk

    private static func developerJunk(
        configuration: Configuration,
        engine: SafetyEngine
    ) throws -> [JunkItem] {
        let fm = FileManager.default
        let skipRoots = [
            home.appendingPathComponent("Library").path,
            home.appendingPathComponent(".Trash").path,
        ]

        guard let enumerator = fm.enumerator(
            at: home,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [],
            errorHandler: { _, _ in true }
        ) else { return [] }

        var items: [JunkItem] = []
        for case let url as URL in enumerator {
            try Task.checkCancellation()
            let path = url.path(percentEncoded: false)

            if skipRoots.contains(where: { path == $0 }) {
                enumerator.skipDescendants()
                continue
            }
            // Keep the walk shallow enough to stay fast on huge home dirs.
            if enumerator.level > 8 {
                enumerator.skipDescendants()
                continue
            }

            guard url.hasDirectoryPath,
                  CategoryDetector.developerMarkerDirectories.contains(url.lastPathComponent)
            else { continue }

            enumerator.skipDescendants()
            let size = url.allocatedSize()
            guard size >= configuration.minimumDeveloperJunkBytes else { continue }

            let project = url.deletingLastPathComponent().lastPathComponent
            items.append(JunkItem(
                url: url,
                size: size,
                label: "\(project) — \(url.lastPathComponent)",
                detail: nil,
                risk: engine.classify(url, suggested: .safe)
            ))
        }
        return items
    }

    // MARK: Trash

    private static func trash(engine: SafetyEngine) -> [JunkItem] {
        var items: [JunkItem] = []

        for child in home.appendingPathComponent(".Trash").shallowChildren() {
            let size = child.allocatedSize()
            items.append(JunkItem(
                url: child,
                size: size,
                label: child.lastPathComponent,
                detail: "User Trash",
                risk: engine.classify(child, suggested: .safe)
            ))
        }

        // Per-volume trashes on mounted external volumes.
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil,
            options: [.skipHiddenVolumes]
        ) ?? []
        for volume in volumes where volume.path != "/" {
            let volumeTrash = volume.appendingPathComponent(".Trashes/\(getuid())")
            for child in volumeTrash.shallowChildren() {
                items.append(JunkItem(
                    url: child,
                    size: child.allocatedSize(),
                    label: child.lastPathComponent,
                    detail: "Trash on \(volume.lastPathComponent)",
                    risk: engine.classify(child, suggested: .safe)
                ))
            }
        }
        return items
    }

    // MARK: Mail attachments

    private static func mailAttachments(engine: SafetyEngine) -> [JunkItem] {
        // ONLY the attachments cache — never anything else in Mail's container.
        let downloads = home.appendingPathComponent(
            "Library/Containers/com.apple.mail/Data/Library/Mail Downloads"
        )
        return downloads.shallowChildren().compactMap { child in
            let size = child.allocatedSize()
            guard size > 0 else { return nil }
            return JunkItem(
                url: child,
                size: size,
                label: child.lastPathComponent,
                detail: "Mail attachment cache",
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            )
        }
    }

    // MARK: Old downloads

    private static func oldDownloads(
        configuration: Configuration,
        engine: SafetyEngine
    ) -> [JunkItem] {
        let cutoff = Date().addingTimeInterval(
            -Double(configuration.oldDownloadsAgeDays) * 24 * 3600
        )
        return home.appendingPathComponent("Downloads").shallowChildren().compactMap { child in
            guard let values = try? child.resourceValues(
                forKeys: [.contentModificationDateKey]
            ), let modified = values.contentModificationDate, modified < cutoff else {
                return nil
            }
            let size = child.allocatedSize()
            guard size > 0 else { return nil }
            return JunkItem(
                url: child,
                size: size,
                label: child.lastPathComponent,
                detail: "Unchanged since \(modified.formatted(date: .abbreviated, time: .omitted))",
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            )
        }
    }

    // MARK: Broken preferences

    private static func brokenPreferences(engine: SafetyEngine) -> [JunkItem] {
        let prefs = home.appendingPathComponent("Library/Preferences")
        return prefs.shallowChildren().compactMap { child in
            guard child.pathExtension == "plist",
                  let data = try? Data(contentsOf: child), !data.isEmpty else { return nil }
            // A preference file that no longer parses is junk.
            let parses = (try? PropertyListSerialization.propertyList(
                from: data, options: [], format: nil
            )) != nil
            guard !parses else { return nil }
            return JunkItem(
                url: child,
                size: child.allocatedSize(),
                label: child.deletingPathExtension().lastPathComponent,
                detail: "Unreadable preference file",
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            )
        }
    }

    // MARK: Helpers

    private static func appName(forBundleID id: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
            return nil
        }
        return url.deletingPathExtension().lastPathComponent
    }
}
