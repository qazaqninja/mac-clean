import SwiftUI

struct FilterBar: View {
    @Environment(LargeFilesViewModel.self) private var viewModel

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

            Picker("Kind", selection: $vm.kindFilter) {
                Text("All kinds").tag(FileKind?.none)
                ForEach(FileKind.allCases) { kind in
                    Label(kind.displayName, systemImage: kind.icon)
                        .tag(FileKind?.some(kind))
                }
            }
            .pickerStyle(.menu)
            .frame(width: 120)

            Picker("Age", selection: $vm.ageFilter) {
                ForEach(AgeFilter.allCases) { age in
                    Text(age.rawValue).tag(age)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 110)

            Picker("Sort", selection: $vm.sortOrder) {
                Text("Size ↓").tag(LargeFilesViewModel.SortOrder.sizeDescending)
                Text("Size ↑").tag(LargeFilesViewModel.SortOrder.sizeAscending)
                Text("Name").tag(LargeFilesViewModel.SortOrder.nameAscending)
                Text("Date").tag(LargeFilesViewModel.SortOrder.dateDescending)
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
