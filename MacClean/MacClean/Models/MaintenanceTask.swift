import Foundation

/// The maintenance toolbox. Each task knows whether it needs admin rights
/// and whether it's available on this machine at all.
enum MaintenanceTask: String, CaseIterable, Identifiable, Sendable {
    case purgeUserCaches
    case flushDNS
    case rebuildSpotlight
    case runPeriodicScripts
    case freeRAM
    case deleteUnavailableSimulators

    var id: String { rawValue }

    var title: String {
        switch self {
        case .purgeUserCaches: "Purge User Caches"
        case .flushDNS: "Flush DNS Cache"
        case .rebuildSpotlight: "Rebuild Spotlight Index"
        case .runPeriodicScripts: "Run Periodic Scripts"
        case .freeRAM: "Free RAM"
        case .deleteUnavailableSimulators: "Delete Unavailable Simulators"
        }
    }

    var explanation: String {
        switch self {
        case .purgeUserCaches:
            "Removes the contents of ~/Library/Caches that the safety engine verifies as regenerable."
        case .flushDNS:
            "Clears the DNS resolver cache. Fixes stale lookups after network or VPN changes."
        case .rebuildSpotlight:
            "Erases and rebuilds the Spotlight index. Search will be incomplete while it re-indexes."
        case .runPeriodicScripts:
            "Runs macOS's daily, weekly, and monthly housekeeping scripts immediately."
        case .freeRAM:
            "Forces macOS to flush disk caches from memory. Useful before heavy workloads."
        case .deleteUnavailableSimulators:
            "Removes simulator devices for runtimes Xcode no longer has, via simctl (keeps CoreSimulator's registry consistent)."
        }
    }

    var icon: String {
        switch self {
        case .purgeUserCaches: "archivebox"
        case .flushDNS: "network"
        case .rebuildSpotlight: "magnifyingglass.circle"
        case .runPeriodicScripts: "calendar.badge.clock"
        case .freeRAM: "memorychip"
        case .deleteUnavailableSimulators: "iphone.slash"
        }
    }

    var needsAdmin: Bool {
        switch self {
        case .purgeUserCaches, .deleteUnavailableSimulators: false
        case .flushDNS, .rebuildSpotlight, .runPeriodicScripts, .freeRAM: true
        }
    }

    /// Whether this Mac can run the task at all.
    var isAvailable: Bool {
        let fm = FileManager.default
        switch self {
        case .freeRAM:
            return fm.fileExists(atPath: "/usr/sbin/purge")
        case .deleteUnavailableSimulators:
            return fm.fileExists(atPath: "/usr/bin/xcrun")
                && fm.fileExists(atPath: NSHomeDirectory() + "/Library/Developer/CoreSimulator")
        default:
            return true
        }
    }
}
