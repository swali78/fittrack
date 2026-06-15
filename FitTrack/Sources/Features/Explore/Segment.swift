import Foundation
import CoreLocation

/// A leaderboard segment (PRD 6.3). Mirrors the backend `/segments` response shape.
struct Segment: Identifiable, Codable {
    let id: UUID
    let name: String
    let distance: Double        // metres
    let elevationGain: Double    // metres
    let startLat: Double
    let startLng: Double

    var start: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: startLat, longitude: startLng)
    }
}

/// One ranked effort on a segment's leaderboard (PRD 8.2 — rank, name, time, date).
struct LeaderboardEntry: Identifiable, Codable {
    let id: UUID
    let rank: Int
    let athleteName: String
    let timeSeconds: TimeInterval
    let date: Date
    let isCurrentUser: Bool
}

/// Local stub for segment data. Replace the bodies with URLSession calls to the FastAPI
/// backend in Phase 3 — the view layer already consumes this interface.
enum SegmentService {
    static let sampleSegments: [Segment] = [
        Segment(id: UUID(), name: "Riverside 5K Loop", distance: 5000, elevationGain: 42,
                startLat: 37.7749, startLng: -122.4194),
        Segment(id: UUID(), name: "Hilltop Climb", distance: 2300, elevationGain: 180,
                startLat: 37.7599, startLng: -122.4148),
        Segment(id: UUID(), name: "Bayfront Sprint", distance: 1000, elevationGain: 8,
                startLat: 37.8079, startLng: -122.4177)
    ]

    /// Sample leaderboard, pre-seeded to avoid an empty cold-start (PRD risk mitigation).
    static func leaderboard(for segment: Segment) -> [LeaderboardEntry] {
        let names = ["Rayan K.", "Amal S.", "Sarah M.", "Leo T.", "Nadia R.", "You", "Omar B.", "Priya N."]
        let base = segment.distance / 3.5 // rough seconds at ~3.5 m/s
        return names.enumerated().map { i, name in
            LeaderboardEntry(
                id: UUID(),
                rank: i + 1,
                athleteName: name,
                timeSeconds: base + Double(i) * 7.5,
                date: Calendar.current.date(byAdding: .day, value: -i, to: Date()) ?? Date(),
                isCurrentUser: name == "You"
            )
        }
    }
}
