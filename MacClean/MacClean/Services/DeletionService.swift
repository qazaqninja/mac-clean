import Foundation

enum DeletionMode: String, CaseIterable, Identifiable {
    case trash = "Move to Trash"
    case permanent = "Delete Permanently"

    var id: String { rawValue }
}

struct DeletionResult: Identifiable {
    let id = UUID()
    let url: URL
    let success: Bool
    let error: String?
}

enum DeletionService {
    static func delete(items: [FileItem], mode: DeletionMode) -> [DeletionResult] {
        var results: [DeletionResult] = []
        let fm = FileManager.default

        for item in items {
            do {
                switch mode {
                case .trash:
                    try fm.trashItem(at: item.url, resultingItemURL: nil)
                case .permanent:
                    try fm.removeItem(at: item.url)
                }
                results.append(DeletionResult(url: item.url, success: true, error: nil))
            } catch {
                results.append(DeletionResult(url: item.url, success: false, error: error.localizedDescription))
            }
        }

        return results
    }
}
