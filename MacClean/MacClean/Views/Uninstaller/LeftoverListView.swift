import AppKit
import SwiftUI

/// Leftovers grouped by kind, with checkboxes and risk badges. Used both for
/// a selected app's leftovers and for orphan-mode results.
struct LeftoverListView: View {
    let items: [LeftoverItem]
    let selection: Set<UUID>
    let onToggle: (LeftoverItem) -> Void
    /// Show the orphan owner hint instead of the match tier.
    var showOwnerHint = false

    private var grouped: [(kind: LeftoverKind, items: [LeftoverItem])] {
        LeftoverKind.allCases.compactMap { kind in
            let matching = items.filter { $0.kind == kind }
            return matching.isEmpty ? nil : (kind, matching)
        }
    }

    var body: some View {
        List {
            ForEach(grouped, id: \.kind) { group in
                Section {
                    ForEach(group.items) { item in
                        row(for: item)
                    }
                } header: {
                    Label(group.kind.displayName, systemImage: group.kind.icon)
                }
            }
        }
        .listStyle(.inset)
    }

    private func row(for item: LeftoverItem) -> some View {
        HStack(spacing: 8) {
            if item.risk == .forbidden {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                    .help("Display only — cannot be removed from here.")
            } else {
                Toggle("", isOn: Binding(
                    get: { selection.contains(item.id) },
                    set: { _ in onToggle(item) }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.lastPathComponent)
                    .lineLimit(1)
                Text(showOwnerHint ? (item.ownerHint ?? item.path) : item.path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .help(item.path)

            Spacer()

            if item.matchTier != .exactBundleID {
                Text(item.matchTier.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            RiskBadge(level: item.risk)

            Text(item.formattedSize)
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 70, alignment: .trailing)

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Image(systemName: "magnifyingglass.circle")
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
    }
}
