import Foundation

/// The kind of activity being recorded. Affects pacing units and iconography (PRD 6.4 P1).
enum ActivityType: String, Codable, CaseIterable, Identifiable {
    case run
    case cycle
    case walk
    case hike

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .run: return "Run"
        case .cycle: return "Cycle"
        case .walk: return "Walk"
        case .hike: return "Hike"
        }
    }

    var symbolName: String {
        switch self {
        case .run: return "figure.run"
        case .cycle: return "bicycle"
        case .walk: return "figure.walk"
        case .hike: return "figure.hiking"
        }
    }

    /// Cyclists think in speed (km/h); runners/walkers/hikers think in pace (min/km).
    var usesSpeedInsteadOfPace: Bool { self == .cycle }

    /// MET value used for calorie estimation (PRD 6.4 — MET formula). Rough mid-intensity defaults.
    var metValue: Double {
        switch self {
        case .run: return 9.8
        case .cycle: return 7.5
        case .walk: return 3.8
        case .hike: return 6.0
        }
    }
}
