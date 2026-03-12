import SwiftUI

struct PermissionAlertView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text("Full Disk Access Required")
                .font(.title2)
                .fontWeight(.bold)

            Text("Mac Clean needs Full Disk Access to scan all directories, including Library caches, logs, and system files.\n\nWithout it, the scan will only find items in accessible locations.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400)

            HStack(spacing: 12) {
                Button("Continue Without") {
                    dismiss()
                }
                .buttonStyle(.bordered)

                Button("Open System Settings") {
                    PermissionChecker.openFullDiskAccessSettings()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}
