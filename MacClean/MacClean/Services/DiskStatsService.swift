import Foundation

struct DiskStats: Sendable {
    let totalCapacity: Int64
    let availableCapacity: Int64

    var usedCapacity: Int64 { max(0, totalCapacity - availableCapacity) }
    var usedFraction: Double {
        totalCapacity > 0 ? Double(usedCapacity) / Double(totalCapacity) : 0
    }
}

enum DiskStatsService {
    /// Capacity of the boot volume. Uses "important usage" availability,
    /// which matches the number Finder shows (purgeable space counts as free).
    static func rootVolumeStats() -> DiskStats? {
        let url = URL(fileURLWithPath: "/")
        guard let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
        ]), let total = values.volumeTotalCapacity else { return nil }

        let available = values.volumeAvailableCapacityForImportantUsage ?? 0
        return DiskStats(totalCapacity: Int64(total), availableCapacity: available)
    }

    /// Display name of the boot volume ("Macintosh HD" on most Macs).
    static func rootVolumeName() -> String {
        let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeNameKey])
        return values?.volumeName ?? "Startup Disk"
    }
}
