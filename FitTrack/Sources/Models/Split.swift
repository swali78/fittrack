import Foundation
import SwiftData

/// A per-kilometre (or per-mile) split row for the workout detail table (PRD 6.2 — pace splits).
@Model
final class Split {
    /// 1-based index of this split.
    var index: Int
    /// Distance covered by this split in metres (usually 1000, last split may be shorter).
    var distance: Double
    /// Time for this split in seconds.
    var duration: TimeInterval
    /// Elevation change across this split in metres.
    var elevationDelta: Double
    /// Average heart rate for this split, if available (PRD 6.4 P1).
    var averageHeartRate: Double?

    var workout: Workout?

    init(
        index: Int,
        distance: Double,
        duration: TimeInterval,
        elevationDelta: Double,
        averageHeartRate: Double? = nil
    ) {
        self.index = index
        self.distance = distance
        self.duration = duration
        self.elevationDelta = elevationDelta
        self.averageHeartRate = averageHeartRate
    }

    /// Pace for this split in seconds per kilometre.
    var paceSecPerKm: Double {
        guard distance > 0 else { return 0 }
        return duration / (distance / 1000.0)
    }
}
