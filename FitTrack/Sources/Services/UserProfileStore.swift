import Foundation
import SwiftUI

/// Lightweight user preferences backed by UserDefaults. Account/JWT handling lives in AuthService.
@MainActor
final class UserProfileStore: ObservableObject {
    static let shared = UserProfileStore()

    @AppStorage("displayName") var displayName: String = "Athlete"
    @AppStorage("weightKg") var weightKg: Double = 70
    @AppStorage("distanceUnitRaw") private var distanceUnitRaw: String = DistanceUnit.metric.rawValue
    @AppStorage("lowPowerMode") var lowPowerMode: Bool = false

    var distanceUnit: DistanceUnit {
        get { DistanceUnit(rawValue: distanceUnitRaw) ?? .metric }
        set { distanceUnitRaw = newValue.rawValue; objectWillChange.send() }
    }

    var formatters: Formatters { Formatters(unit: distanceUnit) }
}
