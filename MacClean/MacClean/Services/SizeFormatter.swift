import Foundation

enum SizeFormatter {
    static let shared = Instance()

    struct Instance {
        private let formatter: ByteCountFormatter = {
            let f = ByteCountFormatter()
            f.countStyle = .file
            f.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
            return f
        }()

        func format(bytes: Int64) -> String {
            formatter.string(fromByteCount: bytes)
        }
    }
}
