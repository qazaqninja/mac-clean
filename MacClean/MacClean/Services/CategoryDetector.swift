import Foundation

enum CategoryDetector {
    static let developerMarkerDirectories: Set<String> = [
        "node_modules", ".build", "DerivedData", "Pods", "venv", ".venv",
        "__pycache__", ".gradle", ".cargo", ".next", ".tox",
        ".mypy_cache", ".pytest_cache", ".pub-cache", ".stack-work",
        "elm-stuff"
    ]

    private static let developerMarkers: Set<String> = [
        "node_modules", ".build", "DerivedData", "Pods", "venv", ".venv",
        "__pycache__", ".gradle", ".cargo", "target", ".next", "dist",
        ".tox", ".mypy_cache", ".pytest_cache", "build", ".pub-cache",
        "vendor", "elm-stuff", ".stack-work"
    ]

    private static let cachePathComponents: Set<String> = [
        "Caches", "cache", "Cache"
    ]

    private static let logPathComponents: Set<String> = [
        "Logs", "log", "DiagnosticReports", "CrashReporter"
    ]

    private static let systemPathComponents: Set<String> = [
        ".Trash", "MobileSync", "Mail Downloads", "com.docker.docker"
    ]

    static func detect(url: URL) -> CleanupCategory {
        let components = Set(url.pathComponents)

        // Developer: any marker component in the path
        if !components.isDisjoint(with: developerMarkers) {
            return .developer
        }

        // Caches
        if !components.isDisjoint(with: cachePathComponents) {
            return .caches
        }

        // Logs
        if !components.isDisjoint(with: logPathComponents) {
            return .logs
        }

        // System
        if !components.isDisjoint(with: systemPathComponents) {
            return .system
        }

        // Additional path-based checks
        let path = url.path(percentEncoded: false)
        if path.contains("/Library/Caches/") || path.contains("/Library/Saved Application State/") {
            return .caches
        }
        if path.contains("/Library/Logs/") || path.contains("/var/log/") {
            return .logs
        }
        if path.contains("/.Trash/") || path.contains("/Backups.backupdb/") {
            return .system
        }

        return .other
    }
}
