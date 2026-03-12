import SwiftUI

enum CleanupCategory: String, CaseIterable, Identifiable, Codable {
    case caches
    case logs
    case developer
    case system
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .caches: "Caches"
        case .logs: "Logs"
        case .developer: "Developer"
        case .system: "System"
        case .other: "Other"
        }
    }

    var icon: String {
        switch self {
        case .caches: "archivebox"
        case .logs: "doc.text"
        case .developer: "hammer"
        case .system: "gearshape"
        case .other: "folder"
        }
    }

    var color: Color {
        switch self {
        case .caches: .orange
        case .logs: .blue
        case .developer: .purple
        case .system: .red
        case .other: .gray
        }
    }
}
