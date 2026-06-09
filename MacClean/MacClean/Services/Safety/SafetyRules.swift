import Foundation

/// Static path rules consulted by `SafetyEngine`. All matching is component-wise
/// (so "…/Library/Mail" never matches "…/Library/Mail Downloads").
enum SafetyRules {
    static let homePath = FileManager.default
        .homeDirectoryForCurrentUser
        .path(percentEncoded: false)
        .removingTrailingSlash

    /// Paths that must never be deleted, *including everything inside them*.
    static let forbiddenSubtrees: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/etc",
        "/private/etc",
        "/private/var/db",
        "/var/db",
        "/Library/Apple",
        homePath + "/Library/Mobile Documents",                              // iCloud Drive
        homePath + "/Library/Containers/com.apple.mail/Data/Library/Mail",   // Mail message store
    ]

    /// Path components that mark a subtree as forbidden wherever they appear.
    static let forbiddenComponents: Set<String> = [
        "Backups.backupdb",   // Time Machine
    ]

    /// Component suffixes that mark forbidden bundles (e.g. Photos libraries).
    static let forbiddenComponentSuffixes: [String] = [
        ".photoslibrary",
        ".aplibrary",
    ]

    /// Paths whose *node itself* must never be deleted, though their children may be.
    static let forbiddenNodes: Set<String> = [
        "/",
        "/Users",
        "/Applications",
        "/Applications/Utilities",
        "/Library",
        "/private",
        "/private/var",
        "/private/tmp",
        "/var",
        "/tmp",
        "/opt",
        "/Volumes",
        "/Library/Caches",
        "/Library/Logs",
        homePath,
        homePath + "/Library",
        homePath + "/Library/Caches",
        homePath + "/Library/Logs",
        homePath + "/Library/Preferences",
        homePath + "/Library/Application Support",
        homePath + "/Library/Containers",
        homePath + "/Library/Group Containers",
        homePath + "/Library/LaunchAgents",
        homePath + "/Library/Developer",
        homePath + "/Documents",
        homePath + "/Desktop",
        homePath + "/Downloads",
        homePath + "/Pictures",
        homePath + "/Movies",
        homePath + "/Music",
        homePath + "/.Trash",
    ]

    /// Roots that are independently known-regenerable: their contents (and for
    /// build-product roots, the root itself) may be auto-selected as safe.
    /// Note the forbidden-node check runs *first*, so roots listed above
    /// (e.g. `~/Library/Caches`) stay protected as nodes while their contents
    /// classify as safe.
    static let safeContentRoots: [String] = [
        homePath + "/Library/Caches",
        "/Library/Caches",
        homePath + "/Library/Logs",
        "/Library/Logs",
        homePath + "/Library/Saved Application State",
        homePath + "/Library/Developer/Xcode/DerivedData",
        homePath + "/Library/Developer/Xcode/iOS DeviceSupport",
        homePath + "/Library/Developer/Xcode/watchOS DeviceSupport",
        homePath + "/Library/Developer/Xcode/tvOS DeviceSupport",
        homePath + "/Library/Developer/CoreSimulator/Caches",
        homePath + "/.Trash",
    ]

    /// Directory names that are unambiguous developer build artifacts.
    /// Deliberately narrower than `CategoryDetector.developerMarkerDirectories` —
    /// generic names like "build", "dist", "target", "vendor" stay at `.review`.
    static let safeDeveloperMarkers: Set<String> = [
        "node_modules", "DerivedData", "__pycache__",
        ".gradle", ".next", ".tox", ".mypy_cache", ".pytest_cache",
        ".pub-cache", ".stack-work", "elm-stuff", "Pods",
    ]
}

extension String {
    var removingTrailingSlash: String {
        self != "/" && hasSuffix("/") ? String(dropLast()) : self
    }

    /// Component-wise "is strictly inside" check: "/a/b" is inside "/a",
    /// but "/a/bc" is not. Root "/" contains every other absolute path.
    func isPathInside(_ ancestor: String) -> Bool {
        if ancestor == "/" { return self != "/" }
        return hasPrefix(ancestor + "/")
    }
}
