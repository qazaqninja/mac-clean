import Foundation

struct DuplicateMember: Identifiable, Sendable, Hashable {
    let id: UUID
    let url: URL
    let path: String
    let modificationDate: Date?

    init(url: URL, modificationDate: Date?) {
        self.id = UUID()
        self.url = url
        self.path = url.path(percentEncoded: false)
        self.modificationDate = modificationDate
    }
}

/// Files with identical size and SHA-256 content hash.
struct DuplicateGroup: Identifiable, Sendable {
    /// The content hash doubles as a stable id.
    var id: String { hash }
    let hash: String
    let fileSize: Int64
    var members: [DuplicateMember]

    var fileName: String { members.first?.url.lastPathComponent ?? "" }
    /// Bytes reclaimable by keeping a single copy.
    var wastedBytes: Int64 { fileSize * Int64(max(0, members.count - 1)) }
}
