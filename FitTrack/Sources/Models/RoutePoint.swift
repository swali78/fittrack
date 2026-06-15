import Foundation
import SwiftData

/// A single GPS sample along a route (PRD 5.1 — record elevation alongside GPS).
@Model
final class RoutePoint {
    var latitude: Double
    var longitude: Double
    /// Best available altitude in metres (barometric via CMAltimeter when possible, else GPS).
    var altitude: Double
    /// Horizontal accuracy in metres; surfaced as the GPS accuracy indicator.
    var horizontalAccuracy: Double
    var timestamp: Date
    /// Cumulative distance from route start in metres at this sample.
    var cumulativeDistance: Double

    var workout: Workout?

    init(
        latitude: Double,
        longitude: Double,
        altitude: Double,
        horizontalAccuracy: Double,
        timestamp: Date,
        cumulativeDistance: Double
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.horizontalAccuracy = horizontalAccuracy
        self.timestamp = timestamp
        self.cumulativeDistance = cumulativeDistance
    }
}
