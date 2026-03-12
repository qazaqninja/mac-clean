import SwiftUI

struct FilterBar: View {
    @Environment(ScannerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        HStack(spacing: 8) {
            TextField("Search paths...", text: $vm.searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 300)

            Divider()
                .frame(height: 20)

            ForEach(CleanupCategory.allCases) { category in
                FilterChip(
                    category: category,
                    isSelected: viewModel.selectedCategory == category
                ) {
                    if viewModel.selectedCategory == category {
                        viewModel.selectedCategory = nil
                    } else {
                        viewModel.selectedCategory = category
                    }
                }
            }

            Spacer()

            Picker("Sort", selection: $vm.sortOrder) {
                Text("Size ↓").tag(ScannerViewModel.SortOrder.sizeDescending)
                Text("Size ↑").tag(ScannerViewModel.SortOrder.sizeAscending)
                Text("Name").tag(ScannerViewModel.SortOrder.nameAscending)
                Text("Date").tag(ScannerViewModel.SortOrder.dateDescending)
            }
            .pickerStyle(.menu)
            .frame(width: 100)
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }
}

struct FilterChip: View {
    let category: CleanupCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(category.displayName, systemImage: category.icon)
                .font(.caption)
                .fontWeight(.medium)
        }
        .buttonStyle(.bordered)
        .tint(isSelected ? category.color : .secondary)
    }
}
