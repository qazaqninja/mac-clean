import Foundation

/// Immutable directory-size tree for Space Lens. Children are sorted by size
/// (descending); long tails are collapsed into a synthetic "Other" node so the
/// tree stays small even for full-disk indexes.
struct DirNode: Identifiable, Sendable {
    let id: UUID
    let name: String
    let path: String
    let size: Int64
    let isDirectory: Bool
    let children: [DirNode]
    /// True for the synthetic "Other (n items)" rollup node.
    let isSyntheticOther: Bool

    init(
        name: String,
        path: String,
        size: Int64,
        isDirectory: Bool,
        children: [DirNode] = [],
        isSyntheticOther: Bool = false
    ) {
        self.id = UUID()
        self.name = name
        self.path = path
        self.size = size
        self.isDirectory = isDirectory
        self.children = children
        self.isSyntheticOther = isSyntheticOther
    }

    var url: URL { URL(fileURLWithPath: path) }
    var formattedSize: String { SizeFormatter.shared.format(bytes: size) }
}

/// Flat record of a large file met during indexing — feeds Large & Old Files.
struct ScannedFile: Sendable {
    let url: URL
    let size: Int64
    let modificationDate: Date?
}
