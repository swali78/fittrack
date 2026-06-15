import Foundation
import SwiftData
import CoreLocation

/// A completed (or in-progress, pre-save) activity. Root persisted entity (PRD 6.2 — local persistence).
@Model
final class Workout {
    @Attribute(.unique) var id: UUID
    var activityTypeRaw: String
    var startedAt: Date
    var endedAt: Date

    /// Moving time in seconds (excludes paused gaps).
    var duration: TimeInterval
    /// Total distance in metres.
    var distance: Double
    /// Cumulative elevation gain / loss in metres.
    var elevationGain: Double
    var elevationLoss: Double
    /// Estimated kilocalories (PRD 6.4 P1).
    var calories: Double
    /// Optional attached photo (PRD 6.4 P1).
    @Attribute(.externalStorage) var photoData: Data?

    /// True once successfully synced to the backend (segments + leaderboard).
    var isSynced: Bool

    @Relationship(deleteRule: .cascade, inverse: \RoutePoint.workout)
    var points: [RoutePoint]

    @Relationship(deleteRule: .cascade, inverse: \Split.workout)
    var splits: [Split]

    init(
        id: UUID = UUID(),
        activityType: ActivityType,
        startedAt: Date,
        endedAt: Date,
        duration: TimeInterval,
        distance: Double,
        elevationGain: Double,
        elevationLoss: Double,
        calories: Double = 0,
        isSynced: Bool = false
    ) {
        self.id = id
        self.activityTypeRaw = activityType.rawValue
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.distance = distance
        self.elevationGain = elevationGain
        self.elevationLoss = elevationLoss
        self.calories = calories
        self.isSynced = isSynced
        self.points = []
        self.splits = []
    }

    var activityType: ActivityType {
        ActivityType(rawValue: activityTypeRaw) ?? .run
    }

    /// Average pace in seconds per kilometre. Returns 0 when distance is negligible.
    var averagePaceSecPerKm: Double {
        guard distance > 10 else { return 0 }
        return duration / (distance / 1000.0)
    }

    /// Average speed in km/h.
    var averageSpeedKmh: Double {
        guard duration > 0 else { return 0 }
        return (distance / 1000.0) / (duration / 3600.0)
    }

    var coordinates: [CLLocationCoordinate2D] {
        points
            .sorted { $0.timestamp < $1.timestamp }
            .map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }
}
