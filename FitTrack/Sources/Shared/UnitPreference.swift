import Foundation
import SwiftUI

/// User's distance unit preference (PRD 6.1 — distance in km/miles by user preference).
enum DistanceUnit: String, CaseIterable, Identifiable {
    case metric
    case imperial

    var id: String { rawValue }
    var displayName: String { self == .metric ? "Kilometres" : "Miles" }
    var shortDistance: String { self == .metric ? "km" : "mi" }
    var metresPerUnit: Double { self == .metric ? 1000.0 : 1609.344 }
}

/// Central place for formatting distance, pace, duration, and elevation consistently.
struct Formatters {
    var unit: DistanceUnit = .metric

    func distance(_ metres: Double, decimals: Int = 2) -> String {
        let value = metres / unit.metresPerUnit
        return String(format: "%.\(decimals)f %@", value, unit.shortDistance)
    }

    func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    /// Pace expects seconds-per-kilometre and converts to the user's unit.
    func pace(_ secPerKm: Double) -> String {
        guard secPerKm > 0, secPerKm.isFinite else { return "--:--" }
        let secPerUnit = secPerKm * (unit.metresPerUnit / 1000.0)
        let m = Int(secPerUnit) / 60
        let s = Int(secPerUnit) % 60
        return String(format: "%d:%02d /%@", m, s, unit.shortDistance)
    }

    func speed(_ kmh: Double) -> String {
        let value = unit == .metric ? kmh : kmh * 0.621371
        return String(format: "%.1f %@", value, unit == .metric ? "km/h" : "mph")
    }

    func elevation(_ metres: Double) -> String {
        if unit == .metric { return String(format: "%.0f m", metres) }
        return String(format: "%.0f ft", metres * 3.28084)
    }
}

private struct FormattersKey: EnvironmentKey {
    static let defaultValue = Formatters()
}

extension EnvironmentValues {
    var formatters: Formatters {
        get { self[FormattersKey.self] }
        set { self[FormattersKey.self] = newValue }
    }
}
