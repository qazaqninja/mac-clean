import AppKit
import QuickLook
import SwiftUI

struct FileListView: View {
    @Environment(LargeFilesViewModel.self) private var viewModel
    @State private var previewURL: URL?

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
                .disabled(item.riskLevel == .forbidden)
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

            TableColumn("Risk") { item in
                RiskBadge(level: item.riskLevel)
            }
            .width(min: 70, ideal: 80, max: 100)

            TableColumn("Path") { item in
                HStack(spacing: 4) {
                    Image(systemName: item.isDirectory ? "folder.fill" : item.fileKind.icon)
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Text(item.path)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.path)
                }
            }

            TableColumn("") { item in
                HStack(spacing: 4) {
                    Button {
                        previewURL = item.url
                    } label: {
                        Image(systemName: "eye")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Quick Look")

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([item.url])
                    } label: {
                        Image(systemName: "folder.badge.magnifyingglass")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Reveal in Finder")

                    Button {
                        viewModel.deleteSingle(item)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red.opacity(0.7))
                    }
                    .buttonStyle(.borderless)
                    .help("Delete this item")
                    .disabled(item.riskLevel == .forbidden)
                }
            }
            .width(90)
        }
        .quickLookPreview($previewURL)
    }
}
