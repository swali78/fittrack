import Foundation
import SwiftData

/// Uploads completed workouts to the backend (PRD §7.3 POST /workouts), which
/// triggers server-side segment matching. Local save is the source of truth;
/// upload marks `isSynced` on success so failed uploads can be retried.
/// Main-actor isolated because it reads/writes SwiftData models.
@MainActor
struct WorkoutSyncService {
    let client: APIClient

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// Uploads one workout. On success marks it synced and saves the context.
    func upload(_ workout: Workout, context: ModelContext) async throws {
        let points = workout.points
            .sorted { $0.timestamp < $1.timestamp }
            .map {
                RoutePointDTO(
                    lat: $0.latitude, lng: $0.longitude, alt: $0.altitude,
                    ts: Self.iso.string(from: $0.timestamp), accuracy: $0.horizontalAccuracy
                )
            }

        let dto = WorkoutCreateDTO(
            activity_type: workout.activityType.rawValue,
            started_at: Self.iso.string(from: workout.startedAt),
            ended_at: Self.iso.string(from: workout.endedAt),
            duration_s: workout.duration,
            distance_m: workout.distance,
            elevation_gain_m: workout.elevationGain,
            elevation_loss_m: workout.elevationLoss,
            calories: workout.calories,
            points: points
        )

        let _: WorkoutDetailDTO = try await client.send("workouts", method: "POST", body: dto)
        workout.isSynced = true
        try? context.save()
    }

    /// Best-effort upload of any not-yet-synced workouts (e.g. recorded offline — PRD 5.4).
    func syncPending(context: ModelContext) async {
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { !$0.isSynced })
        guard let pending = try? context.fetch(descriptor) else { return }
        for workout in pending {
            try? await upload(workout, context: context)
        }
    }
}
