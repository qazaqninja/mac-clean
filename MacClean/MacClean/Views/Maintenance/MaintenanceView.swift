import SwiftUI

struct MaintenanceView: View {
    @Environment(MaintenanceViewModel.self) private var viewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Tools to keep your Mac responsive. Tasks marked Admin show a single password prompt per run.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)

                ForEach(viewModel.availableTasks) { task in
                    MaintenanceTaskRow(task: task)
                }
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Maintenance")
    }
}
