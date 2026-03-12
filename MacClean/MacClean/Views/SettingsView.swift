import SwiftUI

struct SettingsView: View {
    @Environment(ScannerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        Form {
            Section("Scanning") {
                HStack {
                    Text("Default minimum size:")
                    Spacer()
                    Text(SizeFormatter.shared.format(bytes: viewModel.configuration.minimumSizeBytes))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { log10(Double(viewModel.configuration.minimumSizeBytes)) },
                        set: { viewModel.configuration.minimumSizeBytes = Int64(pow(10, $0)) }
                    ),
                    in: 7...10,
                    step: 0.1
                ) {
                    Text("Minimum size")
                }

                Toggle("Include hidden files", isOn: $vm.configuration.includeHiddenFiles)
            }

            Section("Deletion") {
                Picker("Default deletion mode:", selection: $vm.deletionMode) {
                    ForEach(DeletionMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
            }

            Section("Permissions") {
                HStack {
                    if viewModel.hasFullDiskAccess {
                        Label("Full Disk Access granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Full Disk Access not granted", systemImage: "xmark.circle.fill")
                            .foregroundStyle(.red)
                    }

                    Spacer()

                    Button("Open System Settings") {
                        PermissionChecker.openFullDiskAccessSettings()
                    }
                }

                Button("Re-check Permissions") {
                    viewModel.checkPermissions()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 450, height: 350)
    }
}
