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

/// Fetches segment data from the FastAPI backend (PRD §7.3). Falls back to local
/// sample data when the backend is unreachable, so the Explore tab is never blank
/// during a cold start (PRD risk mitigation).
struct SegmentService {
    let client: APIClient

    nonisolated(unsafe) private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// Segments near a coordinate; falls back to samples on failure.
    func nearby(lat: Double, lng: Double, radiusMeters: Double = 10000) async -> [Segment] {
        do {
            let dtos: [SegmentDTO] = try await client.send(
                "segments/nearby?lat=\(lat)&lng=\(lng)&radius_m=\(Int(radiusMeters))"
            )
            return dtos.map(Self.toSegment)
        } catch {
            return Self.sampleSegments
        }
    }

    func leaderboard(for segment: Segment) async -> [LeaderboardEntry] {
        do {
            let dtos: [LeaderboardEntryDTO] = try await client.send(
                "segments/\(segment.id.uuidString)/leaderboard"
            )
            return dtos.map(Self.toEntry)
        } catch {
            return Self.sampleLeaderboard(for: segment)
        }
    }

    private static func toSegment(_ d: SegmentDTO) -> Segment {
        Segment(
            id: UUID(uuidString: d.id) ?? UUID(),
            name: d.name, distance: d.distance_m, elevationGain: d.elevation_gain_m,
            startLat: d.start_lat, startLng: d.start_lng
        )
    }

    private static func toEntry(_ d: LeaderboardEntryDTO) -> LeaderboardEntry {
        LeaderboardEntry(
            id: UUID(), rank: d.rank, athleteName: d.athlete_name,
            timeSeconds: d.time_seconds,
            date: iso.date(from: d.date) ?? Date(),
            isCurrentUser: d.is_current_user
        )
    }

    // MARK: - Offline fallback samples

    static let sampleSegments: [Segment] = [
        Segment(id: UUID(), name: "Riverside 5K Loop", distance: 5000, elevationGain: 42,
                startLat: 37.7749, startLng: -122.4194),
        Segment(id: UUID(), name: "Hilltop Climb", distance: 2300, elevationGain: 180,
                startLat: 37.7599, startLng: -122.4148),
        Segment(id: UUID(), name: "Bayfront Sprint", distance: 1000, elevationGain: 8,
                startLat: 37.8079, startLng: -122.4177)
    ]

    static func sampleLeaderboard(for segment: Segment) -> [LeaderboardEntry] {
        let names = ["Rayan K.", "Amal S.", "Sarah M.", "Leo T.", "Nadia R.", "You", "Omar B.", "Priya N."]
        let base = segment.distance / 3.5
        return names.enumerated().map { i, name in
            LeaderboardEntry(
                id: UUID(), rank: i + 1, athleteName: name,
                timeSeconds: base + Double(i) * 7.5,
                date: Calendar.current.date(byAdding: .day, value: -i, to: Date()) ?? Date(),
                isCurrentUser: name == "You"
            )
        }
    }
}
