import SwiftUI

struct FileListView: View {
    @Environment(ScannerViewModel.self) private var viewModel

    var body: some View {
        Table(viewModel.filteredItems) {
            TableColumn("") { item in
                Toggle(isOn: Binding(
                    get: { item.isSelected },
                    set: { item.isSelected = $0 }
                )) {
                    EmptyView()
                }
                .toggleStyle(.checkbox)
            }
            .width(30)

            TableColumn("Size") { item in
                Text(item.formattedSize)
                    .monospacedDigit()
                    .fontWeight(.medium)
            }
            .width(min: 70, ideal: 80, max: 100)

            TableColumn("Category") { item in
                CategoryBadge(category: item.category)
            }
            .width(min: 90, ideal: 110, max: 130)

            TableColumn("Path") { item in
                HStack(spacing: 4) {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Text(item.path)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.path)
                }
            }

            TableColumn("") { item in
                Button {
                    viewModel.deleteSingle(item)
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red.opacity(0.7))
                }
                .buttonStyle(.borderless)
                .help("Delete this item")
            }
            .width(30)
        }
    }
}
