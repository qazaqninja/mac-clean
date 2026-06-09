import AppKit
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gearshape") }
            SafetySettingsTab()
                .tabItem { Label("Safety", systemImage: "checkmark.shield") }
            PermissionsSettingsTab()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 480, height: 380)
    }
}

// MARK: - General

private struct GeneralSettingsTab: View {
    @Environment(LargeFilesViewModel.self) private var viewModel
    @AppStorage("showMenuBarExtra") private var showMenuBar = true

    var body: some View {
        @Bindable var vm = viewModel

        Form {
            Section("Appearance") {
                Toggle("Show disk monitor in the menu bar", isOn: $showMenuBar)
            }

            Section("Large & Old Files scan") {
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
                Text("Permanent deletion is only ever applied to items the safety engine verifies as regenerable; everything else goes to the Trash.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Safety

private struct SafetySettingsTab: View {
    @Environment(AppState.self) private var appState
    @AppStorage("oldDownloadsAgeDays") private var oldDownloadsAgeDays = 180

    var body: some View {
        Form {
            Section("Excluded locations") {
                if appState.exclusionStore.excludedPaths.isEmpty {
                    Text("MacClean never scans or deletes anything you exclude here.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.exclusionStore.excludedPaths, id: \.self) { path in
                        HStack {
                            Text(path)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(path)
                            Spacer()
                            Button {
                                appState.exclusionStore.remove(path)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                            .help("Remove exclusion")
                        }
                    }
                }

                Button {
                    addExclusion()
                } label: {
                    Label("Add Folder…", systemImage: "plus")
                }
            }

            Section("System Junk") {
                Stepper(value: $oldDownloadsAgeDays, in: 30...720, step: 30) {
                    HStack {
                        Text("Treat downloads as old after:")
                        Spacer()
                        Text("\(oldDownloadsAgeDays) days")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func addExclusion() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Exclude"
        panel.message = "MacClean will never touch the selected items."
        if panel.runModal() == .OK {
            for url in panel.urls {
                appState.exclusionStore.add(url)
            }
        }
    }
}

// MARK: - Permissions

private struct PermissionsSettingsTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            Section("Full Disk Access") {
                HStack {
                    if appState.hasFullDiskAccess {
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
                    appState.checkPermissions()
                }

                Text("Without Full Disk Access, scans skip Library caches, Mail data, and other protected locations.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
