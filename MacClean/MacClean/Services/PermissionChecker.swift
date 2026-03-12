import Foundation
import AppKit

enum PermissionChecker {
    /// Probe-based Full Disk Access check.
    /// Tries to read a TCC-protected file — success means FDA is granted.
    static func hasFullDiskAccess() -> Bool {
        let tccPath = "/Library/Application Support/com.apple.TCC/TCC.db"
        return FileManager.default.isReadableFile(atPath: tccPath)
    }

    /// Opens System Settings → Privacy & Security → Full Disk Access
    static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}
