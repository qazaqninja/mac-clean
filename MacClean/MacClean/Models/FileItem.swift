import Foundation
import Observation

@Observable
final class FileItem: Identifiable {
    let id = UUID()
    let url: URL
    let path: String
    let size: Int64
    let category: CleanupCategory
    let isDirectory: Bool
    let modificationDate: Date?
    var isSelected: Bool = false

    init(url: URL, size: Int64, category: CleanupCategory, isDirectory: Bool, modificationDate: Date?) {
        self.url = url
        self.path = url.path(percentEncoded: false)
        self.size = size
        self.category = category
        self.isDirectory = isDirectory
        self.modificationDate = modificationDate
    }

    var formattedSize: String {
        SizeFormatter.shared.format(bytes: size)
    }
}

extension FileItem: Hashable {
    static func == (lhs: FileItem, rhs: FileItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
