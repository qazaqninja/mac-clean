import SwiftUI

struct PermissionAlertView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var didOpenSettings = false

    var body: some View {
        VStack(spacing: 16) {
            if appState.hasFullDiskAccess {
                grantedState
            } else if didOpenSettings {
                waitingState
            } else {
                initialState
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    // MARK: - Initial State

    private var initialState: some View {
        Group {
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
                    didOpenSettings = true
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: - Waiting State

    private var waitingState: some View {
        Group {
            ProgressView()
                .controlSize(.large)

            Text("Waiting for Permission")
                .font(.title2)
                .fontWeight(.bold)

            Text("Find **Mac Clean** in the Full Disk Access list and toggle it on, then switch back to this app.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400)

            HStack(spacing: 12) {
                Button("Continue Without") {
                    dismiss()
                }
                .buttonStyle(.bordered)

                Button("Open System Settings Again") {
                    PermissionChecker.openFullDiskAccessSettings()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: - Granted State

    private var grantedState: some View {
        Group {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)

            Text("Full Disk Access Granted")
                .font(.title2)
                .fontWeight(.bold)

            Text("Mac Clean now has full access to scan all directories.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400)

            Button("Done") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
