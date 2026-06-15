import Foundation
import CoreLocation
import Combine

/// GPS signal quality, surfaced as the accuracy dot (green/yellow/red) on the tracking screen (PRD 8.2).
enum GPSAccuracyState {
    case good      // <= 10 m  (PRD 6.1 acceptance: accuracy within 10 m)
    case fair      // <= 30 m
    case poor      // > 30 m or invalid
    case searching

    var label: String {
        switch self {
        case .good: return "GPS Strong"
        case .fair: return "GPS Fair"
        case .poor: return "GPS Weak"
        case .searching: return "Acquiring GPS…"
        }
    }
}

/// Thin wrapper over CLLocationManager. Streams authorization + location updates,
/// supports background tracking and a low-power mode (PRD 5.4 edge cases).
@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var latestLocation: CLLocation?
    @Published private(set) var accuracyState: GPSAccuracyState = .searching

    /// Emits each accepted location sample for the recorder to consume.
    let locationSubject = PassthroughSubject<CLLocation, Never>()

    private let manager = CLLocationManager()

    /// Low-power mode reduces update cadence / accuracy to preserve battery (PRD 5.4, Risk: GPS drain).
    private(set) var lowPowerMode = false

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .fitness
        manager.distanceFilter = kCLDistanceFilterNone
    }

    func requestAuthorization() {
        // Request When-In-Use first, then escalate to Always for background tracking (PRD 6.1).
        manager.requestWhenInUseAuthorization()
    }

    func requestAlwaysAuthorization() {
        manager.requestAlwaysAuthorization()
    }

    func startTracking() {
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        applyPowerProfile()
        manager.startUpdatingLocation()
    }

    func stopTracking() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        accuracyState = .searching
    }

    func setLowPowerMode(_ enabled: Bool) {
        lowPowerMode = enabled
        applyPowerProfile()
    }

    private func applyPowerProfile() {
        if lowPowerMode {
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.distanceFilter = 15
        } else {
            manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
            manager.distanceFilter = kCLDistanceFilterNone
        }
    }

    private func evaluateAccuracy(_ location: CLLocation) {
        let acc = location.horizontalAccuracy
        if acc < 0 {
            accuracyState = .poor
        } else if acc <= 10 {
            accuracyState = .good
        } else if acc <= 30 {
            accuracyState = .fair
        } else {
            accuracyState = .poor
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorizationStatus = status }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            for location in locations {
                // Reject stale or wildly inaccurate fixes.
                guard location.horizontalAccuracy >= 0, location.horizontalAccuracy < 100 else { continue }
                guard abs(location.timestamp.timeIntervalSinceNow) < 10 else { continue }
                self.latestLocation = location
                self.evaluateAccuracy(location)
                self.locationSubject.send(location)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.accuracyState = .poor }
    }
}
