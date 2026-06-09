import Foundation
import Observation

@Observable
@MainActor
final class MaintenanceViewModel {
    struct TaskStatus {
        var isRunning = false
        var lastOutput: String?
        var lastError: String?
        var lastRun: Date?
    }

    private(set) var statuses: [MaintenanceTask: TaskStatus] = [:]

    let availableTasks = MaintenanceTask.allCases.filter(\.isAvailable)

    init() {
        for task in availableTasks {
            var status = TaskStatus()
            if let timestamp = UserDefaults.standard.object(
                forKey: lastRunKey(task)
            ) as? Date {
                status.lastRun = timestamp
            }
            statuses[task] = status
        }
    }

    func status(of task: MaintenanceTask) -> TaskStatus {
        statuses[task] ?? TaskStatus()
    }

    func run(_ task: MaintenanceTask) {
        guard statuses[task]?.isRunning != true else { return }
        statuses[task, default: TaskStatus()].isRunning = true
        statuses[task]?.lastError = nil
        statuses[task]?.lastOutput = nil

        Task {
            do {
                let output = try await MaintenanceService.run(task)
                statuses[task]?.lastOutput = output
                let now = Date()
                statuses[task]?.lastRun = now
                UserDefaults.standard.set(now, forKey: lastRunKey(task))
            } catch {
                statuses[task]?.lastError = error.localizedDescription
            }
            statuses[task]?.isRunning = false
        }
    }

    private func lastRunKey(_ task: MaintenanceTask) -> String {
        "maintenance.lastRun.\(task.rawValue)"
    }
}
