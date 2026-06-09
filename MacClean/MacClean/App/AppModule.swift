import SwiftUI

/// The modules of the suite, in sidebar order.
enum AppModule: String, CaseIterable, Identifiable {
    case dashboard
    case smartScan
    case systemJunk
    case uninstaller
    case duplicates
    case spaceLens
    case largeFiles
    case maintenance

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dashboard: "Dashboard"
        case .smartScan: "Smart Scan"
        case .systemJunk: "System Junk"
        case .uninstaller: "Uninstaller"
        case .duplicates: "Duplicates"
        case .spaceLens: "Space Lens"
        case .largeFiles: "Large & Old Files"
        case .maintenance: "Maintenance"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: "gauge.with.dots.needle.bottom.50percent"
        case .smartScan: "sparkles"
        case .systemJunk: "internaldrive"
        case .uninstaller: "trash.slash"
        case .duplicates: "doc.on.doc"
        case .spaceLens: "chart.pie"
        case .largeFiles: "doc.badge.clock"
        case .maintenance: "wrench.and.screwdriver"
        }
    }

    var subtitle: String {
        switch self {
        case .dashboard: "Disk overview at a glance"
        case .smartScan: "One-click cleanup across all modules"
        case .systemJunk: "Caches, logs, and developer junk"
        case .uninstaller: "Remove apps and their leftovers"
        case .duplicates: "Find identical files wasting space"
        case .spaceLens: "Visualize what fills your disk"
        case .largeFiles: "Hunt down big and forgotten files"
        case .maintenance: "Keep your Mac running smoothly"
        }
    }

    struct SidebarSection: Identifiable {
        let id: String
        let title: String
        let modules: [AppModule]
    }

    static let sidebarSections: [SidebarSection] = [
        SidebarSection(id: "overview", title: "Overview", modules: [.dashboard, .smartScan]),
        SidebarSection(id: "cleanup", title: "Cleanup", modules: [.systemJunk, .uninstaller, .duplicates]),
        SidebarSection(id: "explore", title: "Explore", modules: [.spaceLens, .largeFiles]),
        SidebarSection(id: "utilities", title: "Utilities", modules: [.maintenance]),
    ]
}
