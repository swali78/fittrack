import Foundation

/// Codable request/response types mirroring the FastAPI backend (PRD §7.3).
/// Authentication is handled by Clerk; the backend verifies Clerk's JWT, so
/// there are no register/login/token DTOs here.

struct RoutePointDTO: Codable {
    let lat: Double
    let lng: Double
    let alt: Double
    let ts: String        // ISO-8601
    let accuracy: Double
}

struct WorkoutCreateDTO: Encodable {
    let activity_type: String
    let started_at: String
    let ended_at: String
    let duration_s: Double
    let distance_m: Double
    let elevation_gain_m: Double
    let elevation_loss_m: Double
    let calories: Double
    let points: [RoutePointDTO]
}

struct WorkoutDetailDTO: Decodable {
    let id: String
    let activity_type: String
    let started_at: String
    let ended_at: String
    let distance_m: Double
    let duration_s: Double
    let elevation_gain_m: Double
    let elevation_loss_m: Double
    let calories: Double
    let points: [RoutePointDTO]
}

struct SegmentDTO: Decodable {
    let id: String
    let name: String
    let distance_m: Double
    let elevation_gain_m: Double
    let start_lat: Double
    let start_lng: Double
}

struct LeaderboardEntryDTO: Decodable {
    let rank: Int
    let athlete_name: String
    let time_seconds: Double
    let date: String
    let is_current_user: Bool
}

struct ProfileDTO: Decodable {
    let id: String
    let display_name: String
    let activity_count: Int
    let total_distance_m: Double
    let total_duration_s: Double
    let total_elevation_gain_m: Double
}
