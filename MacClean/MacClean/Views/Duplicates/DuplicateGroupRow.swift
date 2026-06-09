import AppKit
import SwiftUI

/// One duplicate set: disclosure header with the wasted size, member rows
/// with keep/delete checkboxes.
struct DuplicateGroupRow: View {
    @Environment(DuplicatesViewModel.self) private var viewModel
    let group: DuplicateGroup

    var body: some View {
        DisclosureGroup {
            ForEach(group.members) { member in
                memberRow(member)
            }
        } label: {
            HStack {
                Image(systemName: "doc.on.doc")
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(group.fileName)
                        .lineLimit(1)
                    Text("\(group.members.count) copies × \(SizeFormatter.shared.format(bytes: group.fileSize))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("wastes \(SizeFormatter.shared.format(bytes: group.wastedBytes))")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.orange)
                    .monospacedDigit()
            }
        }
    }

    private func memberRow(_ member: DuplicateMember) -> some View {
        HStack(spacing: 8) {
            Toggle("", isOn: Binding(
                get: { viewModel.selection.contains(member.id) },
                set: { _ in viewModel.toggleMember(member, in: group) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(!viewModel.canSelect(member, in: group))
            .help(viewModel.canSelect(member, in: group)
                  ? "Select for deletion"
                  : "At least one copy of every file is always kept.")

            VStack(alignment: .leading, spacing: 1) {
                Text(member.path)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let date = member.modificationDate {
                    Text("Modified \(date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .help(member.path)

            Spacer()

            if !viewModel.selection.contains(member.id) {
                Text("KEEP")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(.green)
            }

            Button {
                viewModel.previewURL = member.url
            } label: {
                Image(systemName: "eye")
            }
            .buttonStyle(.plain)
            .help("Quick Look")

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([member.url])
            } label: {
                Image(systemName: "magnifyingglass.circle")
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.leading, 16)
    }
}
