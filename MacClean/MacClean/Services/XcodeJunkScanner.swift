import Foundation

/// Finds Xcode-related junk in its known locations. Everything is gated on
/// `~/Library/Developer` existing, so non-developer Macs skip instantly.
enum XcodeJunkScanner {
    static func scan(engine: SafetyEngine) -> [JunkItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let developer = home.appendingPathComponent("Library/Developer")
        guard FileManager.default.fileExists(atPath: developer.path) else { return [] }

        var items: [JunkItem] = []

        // Derived data — one item per project, regenerated on next build.
        let derivedData = developer.appendingPathComponent("Xcode/DerivedData")
        for child in derivedData.shallowChildren() {
            let name = child.lastPathComponent
            let project = name.split(separator: "-").dropLast().joined(separator: "-")
            items.append(JunkItem(
                url: child,
                size: child.allocatedSize(),
                label: project.isEmpty ? name : project,
                detail: "Derived data",
                risk: engine.classify(child, suggested: .safe)
            ))
        }

        // Device support — debug symbols for OS versions of devices you've attached.
        for platform in ["iOS", "watchOS", "tvOS"] {
            let support = developer.appendingPathComponent("Xcode/\(platform) DeviceSupport")
            for child in support.shallowChildren() {
                items.append(JunkItem(
                    url: child,
                    size: child.allocatedSize(),
                    label: "\(platform) \(child.lastPathComponent)",
                    detail: "Device support",
                    risk: engine.classify(child, suggested: .safe)
                ))
            }
        }

        // Archives — could be undistributed builds; review, never auto-clean.
        let archives = developer.appendingPathComponent("Xcode/Archives")
        for child in archives.shallowChildren() {
            items.append(JunkItem(
                url: child,
                size: child.allocatedSize(),
                label: "Archives \(child.lastPathComponent)",
                detail: "App archives — may contain undistributed builds",
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            ))
        }

        // Simulator caches — single aggregate item.
        let simCaches = developer.appendingPathComponent("CoreSimulator/Caches")
        if FileManager.default.fileExists(atPath: simCaches.path) {
            let size = simCaches.allocatedSize()
            if size > 0 {
                items.append(JunkItem(
                    url: simCaches,
                    size: size,
                    label: "Simulator caches",
                    detail: "CoreSimulator/Caches",
                    risk: engine.classify(simCaches, suggested: .safe)
                ))
            }
        }

        // Simulator devices — per device, review only. Bulk-safe cleanup is
        // offered as the "delete unavailable simulators" maintenance task,
        // which goes through simctl and keeps CoreSimulator's registry in sync.
        let devices = developer.appendingPathComponent("CoreSimulator/Devices")
        for child in devices.shallowChildren() where child.hasDirectoryPath {
            guard child.lastPathComponent != "device_set.plist" else { continue }
            items.append(JunkItem(
                url: child,
                size: child.allocatedSize(),
                label: simulatorName(for: child) ?? child.lastPathComponent,
                detail: "Simulator device",
                risk: engine.classify(child, suggested: .review, atLeast: .review)
            ))
        }

        // Xcode's own cache.
        let xcodeCache = home.appendingPathComponent("Library/Caches/com.apple.dt.Xcode")
        if FileManager.default.fileExists(atPath: xcodeCache.path) {
            let size = xcodeCache.allocatedSize()
            if size > 0 {
                items.append(JunkItem(
                    url: xcodeCache,
                    size: size,
                    label: "Xcode cache",
                    detail: "com.apple.dt.Xcode",
                    risk: engine.classify(xcodeCache, suggested: .safe)
                ))
            }
        }

        return items.filter { $0.size > 0 }.sorted { $0.size > $1.size }
    }

    /// "iPhone 15 — iOS 17.2" from the device directory's device.plist.
    private static func simulatorName(for deviceDir: URL) -> String? {
        let plist = deviceDir.appendingPathComponent("device.plist")
        guard let data = try? Data(contentsOf: plist),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any],
              let name = dict["name"] as? String else { return nil }

        if let runtime = dict["runtime"] as? String {
            let pretty = runtime
                .replacingOccurrences(of: "com.apple.CoreSimulator.SimRuntime.", with: "")
                .split(separator: "-", maxSplits: 1)
                .joined(separator: " ")
                .replacingOccurrences(of: "-", with: ".")
            return "\(name) — \(pretty)"
        }
        return name
    }
}
