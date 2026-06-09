import SwiftUI

struct BulkActionBar: View {
    @Environment(LargeFilesViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        HStack(spacing: 12) {
            Toggle(isOn: Binding(
                get: { viewModel.allSelected },
                set: { _ in viewModel.toggleSelectAll() }
            )) {
                Text("Select All")
                    .font(.caption)
            }
            .toggleStyle(.checkbox)

            if !viewModel.selectedItems.isEmpty {
                Text("\(viewModel.selectedItems.count) selected (\(SizeFormatter.shared.format(bytes: viewModel.totalSelectedSize)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Mode", selection: $vm.deletionMode) {
                    ForEach(DeletionMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 250)

                Button(role: .destructive) {
                    viewModel.showDeleteConfirmation = true
                } label: {
                    Label(
                        "Delete \(viewModel.selectedItems.count) items",
                        systemImage: viewModel.deletionMode == .trash ? "trash" : "trash.slash"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }
}
