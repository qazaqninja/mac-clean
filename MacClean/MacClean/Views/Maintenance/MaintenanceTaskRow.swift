import SwiftUI

struct MaintenanceTaskRow: View {
    @Environment(MaintenanceViewModel.self) private var viewModel
    let task: MaintenanceTask

    private var status: MaintenanceViewModel.TaskStatus {
        viewModel.status(of: task)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: task.icon)
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(task.title)
                            .font(.headline)
                        if task.needsAdmin {
                            Label("Admin", systemImage: "lock.shield")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .help("Asks for your administrator password — one prompt per run.")
                        }
                    }
                    Text(task.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Button {
                        viewModel.run(task)
                    } label: {
                        if status.isRunning {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 36)
                        } else {
                            Text("Run")
                                .frame(width: 36)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(status.isRunning)

                    if let lastRun = status.lastRun {
                        Text("Last run \(lastRun.formatted(.relative(presentation: .named)))")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if let output = status.lastOutput {
                Label(output, systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .padding(.leading, 40)
            }
            if let error = status.lastError {
                Label(error, systemImage: "xmark.circle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.leading, 40)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }
}
