import SwiftUI

/// Sidebar-style row for one junk category: group checkbox, name, size.
struct JunkGroupRow: View {
    @Environment(SystemJunkViewModel.self) private var viewModel
    let group: JunkGroup

    var body: some View {
        HStack(spacing: 8) {
            Toggle("", isOn: Binding(
                get: { viewModel.isGroupFullySelected(group.kind) },
                set: { _ in viewModel.toggleGroup(group.kind) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .help("Select or deselect every item in \(group.kind.displayName)")

            Label {
                Text(group.kind.displayName)
            } icon: {
                Image(systemName: group.kind.icon)
                    .foregroundStyle(group.kind.color)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 1) {
                Text(SizeFormatter.shared.format(bytes: group.totalSize))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Text("\(viewModel.selectedCount(in: group.kind))/\(group.items.count) selected")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
    }
}
