import Foundation
import CoreLocation
import CoreMotion
import Combine
import SwiftData

/// Recording lifecycle for the live tracking screen (PRD 6.1 — Start / Pause / Stop).
enum RecordingState {
    case idle
    case recording
    case paused
}

/// A lightweight in-memory sample captured during an active session.
/// Persisted to SwiftData only on Stop (PRD 6.1 — save to local DB before any network call).
struct LiveSample {
    let coordinate: CLLocationCoordinate2D
    let altitude: Double
    let horizontalAccuracy: Double
    let timestamp: Date
    let cumulativeDistance: Double
}

/// Owns the live workout: accumulates distance, elevation, splits, and exposes live stats.
@MainActor
final class WorkoutRecorder: ObservableObject {
    @Published private(set) var state: RecordingState = .idle
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var distance: Double = 0          // metres
    @Published private(set) var currentPaceSecPerKm: Double = 0
    @Published private(set) var currentSpeedKmh: Double = 0
    @Published private(set) var elevationGain: Double = 0
    @Published private(set) var elevationLoss: Double = 0
    @Published private(set) var samples: [LiveSample] = []
    @Published var activityType: ActivityType = .run

    private var location: LocationManager
    private let altimeter = CMAltimeter()
    private var cancellables = Set<AnyCancellable>()
    private var timer: Timer?

    private var startDate: Date?
    private var accumulatedBeforePause: TimeInterval = 0
    private var segmentStart: Date?
    private var lastCoordinate: CLLocationCoordinate2D?
    private var lastAltitude: Double?
    private var baselineRelativeAltitude: Double?

    // Rolling pace window over the last few samples for a stable "current pace" reading.
    private var recentForPace: [(distance: Double, time: Date)] = []

    init(location: LocationManager) {
        self.location = location
        subscribe(to: location)
    }

    /// Re-point the recorder at the shared environment LocationManager (see TrackView.init note).
    func rebind(to location: LocationManager) {
        self.location = location
        cancellables.removeAll()
        subscribe(to: location)
    }

    private func subscribe(to location: LocationManager) {
        location.locationSubject
            .sink { [weak self] loc in self?.ingest(loc) }
            .store(in: &cancellables)
    }

    // MARK: - Controls

    func start(activityType: ActivityType) {
        guard state == .idle else { return }
        self.activityType = activityType
        reset()
        startDate = Date()
        segmentStart = Date()
        state = .recording
        location.startTracking()
        startAltimeter()
        startTimer()
    }

    func pause() {
        guard state == .recording else { return }
        accumulatedBeforePause += Date().timeIntervalSince(segmentStart ?? Date())
        segmentStart = nil
        state = .paused
        timer?.invalidate()
        // Keep last position so the route doesn't jump on resume (PRD 6.1 — Pause preserves GPS position).
    }

    func resume() {
        guard state == .paused else { return }
        segmentStart = Date()
        state = .recording
        startTimer()
    }

    /// Stops recording and persists the workout. Returns the saved model, or nil if nothing was recorded.
    @discardableResult
    func stopAndSave(context: ModelContext) -> Workout? {
        guard state != .idle else { return nil }
        if state == .recording {
            accumulatedBeforePause += Date().timeIntervalSince(segmentStart ?? Date())
        }
        timer?.invalidate()
        location.stopTracking()
        altimeter.stopRelativeAltitudeUpdates()

        let started = startDate ?? Date()
        let ended = Date()
        let workout = Workout(
            activityType: activityType,
            startedAt: started,
            endedAt: ended,
            duration: accumulatedBeforePause,
            distance: distance,
            elevationGain: elevationGain,
            elevationLoss: elevationLoss,
            calories: StatsCalculator.calories(
                activityType: activityType,
                durationSeconds: accumulatedBeforePause,
                weightKg: UserProfileStore.shared.weightKg
            )
        )
        context.insert(workout)

        for s in samples {
            let p = RoutePoint(
                latitude: s.coordinate.latitude,
                longitude: s.coordinate.longitude,
                altitude: s.altitude,
                horizontalAccuracy: s.horizontalAccuracy,
                timestamp: s.timestamp,
                cumulativeDistance: s.cumulativeDistance
            )
            p.workout = workout
            context.insert(p)
        }

        for split in StatsCalculator.computeSplits(samples: samples) {
            split.workout = workout
            context.insert(split)
        }

        try? context.save()
        state = .idle
        return workout
    }

    func discard() {
        timer?.invalidate()
        location.stopTracking()
        altimeter.stopRelativeAltitudeUpdates()
        reset()
        state = .idle
    }

    // MARK: - Ingestion

    private func ingest(_ loc: CLLocation) {
        guard state == .recording else { return }
        let coord = loc.coordinate
        let now = loc.timestamp

        if let last = lastCoordinate {
            let prev = CLLocation(latitude: last.latitude, longitude: last.longitude)
            let delta = loc.distance(from: prev)
            // Ignore GPS jitter while effectively stationary.
            if delta > 1 {
                distance += delta
                updatePace(now: now)
            }
        }
        lastCoordinate = coord

        let altitude = bestAltitude(for: loc)
        if let prevAlt = lastAltitude {
            let diff = altitude - prevAlt
            if diff > 0.5 { elevationGain += diff }
            else if diff < -0.5 { elevationLoss += -diff }
        }
        lastAltitude = altitude
        currentSpeedKmh = max(0, loc.speed) * 3.6

        samples.append(LiveSample(
            coordinate: coord,
            altitude: altitude,
            horizontalAccuracy: loc.horizontalAccuracy,
            timestamp: now,
            cumulativeDistance: distance
        ))
    }

    private func updatePace(now: Date) {
        recentForPace.append((distance, now))
        // Keep ~last 30s window.
        recentForPace.removeAll { now.timeIntervalSince($0.time) > 30 }
        guard let first = recentForPace.first, recentForPace.count > 1 else { return }
        let dDist = distance - first.distance
        let dTime = now.timeIntervalSince(first.time)
        guard dDist > 5, dTime > 0 else { return }
        currentPaceSecPerKm = dTime / (dDist / 1000.0)
    }

    /// Prefer barometric relative altitude (more accurate per PRD 13) layered on the GPS baseline.
    private func bestAltitude(for loc: CLLocation) -> Double {
        if let baseline = baselineRelativeAltitude {
            return baseline + relativeAltitude
        }
        return loc.altitude
    }

    private var relativeAltitude: Double = 0

    private func startAltimeter() {
        guard CMAltimeter.isRelativeAltitudeAvailable() else { return }
        baselineRelativeAltitude = location.latestLocation?.altitude
        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            self.relativeAltitude = data.relativeAltitude.doubleValue
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard state == .recording, let segStart = segmentStart else { return }
        elapsed = accumulatedBeforePause + Date().timeIntervalSince(segStart)
    }

    private func reset() {
        elapsed = 0
        distance = 0
        currentPaceSecPerKm = 0
        currentSpeedKmh = 0
        elevationGain = 0
        elevationLoss = 0
        samples = []
        accumulatedBeforePause = 0
        startDate = nil
        segmentStart = nil
        lastCoordinate = nil
        lastAltitude = nil
        baselineRelativeAltitude = nil
        relativeAltitude = 0
        recentForPace = []
    }
}
