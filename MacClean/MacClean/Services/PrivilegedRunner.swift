import Foundation

/// Runs shell commands, optionally with administrator privileges via
/// osascript's native password sheet. Chosen over an SMAppService helper:
/// no install lifecycle, no XPC, perfect fit for occasional maintenance
/// buttons. Batch multi-step commands with `&&` so one click means one
/// password prompt.
enum PrivilegedRunner {
    enum RunError: LocalizedError {
        case cancelled
        case failed(status: Int32, message: String)

        var errorDescription: String? {
            switch self {
            case .cancelled:
                "The administrator prompt was cancelled."
            case .failed(let status, let message):
                message.isEmpty ? "Command failed (exit \(status))." : message
            }
        }
    }

    static func runAsAdmin(_ command: String) async throws -> String {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(escaped)\" with administrator privileges"
        return try await execute("/usr/bin/osascript", arguments: ["-e", script])
    }

    static func run(_ command: String) async throws -> String {
        try await execute("/bin/zsh", arguments: ["-c", command])
    }

    private static func execute(_ launchPath: String, arguments: [String]) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: launchPath)
            process.arguments = arguments

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr

            try process.run()
            let outData = stdout.fileHandleForReading.readDataToEndOfFile()
            let errData = stderr.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()

            let output = String(data: outData, encoding: .utf8) ?? ""
            if process.terminationStatus != 0 {
                let message = String(data: errData, encoding: .utf8) ?? ""
                if message.contains("User canceled") || message.contains("-128") {
                    throw RunError.cancelled
                }
                throw RunError.failed(
                    status: process.terminationStatus,
                    message: message.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            return output.trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }
}
