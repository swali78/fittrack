import Foundation

/// Computed personal records across a user's workouts (PRD 6.2 — automatic PR detection).
/// Kept as a pure computation over persisted workouts rather than a stored entity, so it
/// always reflects the current history.
struct PersonalRecord: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let symbol: String
    let workoutID: UUID?
}

enum PersonalRecords {
    static func compute(from workouts: [Workout], formatters: Formatters) -> [PersonalRecord] {
        guard !workouts.isEmpty else { return [] }
        var records: [PersonalRecord] = []

        // Longest distance.
        if let longest = workouts.max(by: { $0.distance < $1.distance }) {
            records.append(PersonalRecord(
                title: "Longest Activity",
                value: formatters.distance(longest.distance),
                symbol: "arrow.left.and.right",
                workoutID: longest.id
            ))
        }

        // Fastest average pace (runs/walks/hikes only — pace, not speed).
        let paced = workouts.filter { !$0.activityType.usesSpeedInsteadOfPace && $0.distance > 500 }
        if let fastest = paced.min(by: { $0.averagePaceSecPerKm < $1.averagePaceSecPerKm }),
           fastest.averagePaceSecPerKm > 0 {
            records.append(PersonalRecord(
                title: "Fastest Pace",
                value: formatters.pace(fastest.averagePaceSecPerKm),
                symbol: "bolt.fill",
                workoutID: fastest.id
            ))
        }

        // Most elevation gain.
        if let climber = workouts.max(by: { $0.elevationGain < $1.elevationGain }), climber.elevationGain > 0 {
            records.append(PersonalRecord(
                title: "Most Climbing",
                value: formatters.elevation(climber.elevationGain),
                symbol: "mountain.2.fill",
                workoutID: climber.id
            ))
        }

        // Longest duration.
        if let endurance = workouts.max(by: { $0.duration < $1.duration }) {
            records.append(PersonalRecord(
                title: "Longest Time",
                value: formatters.duration(endurance.duration),
                symbol: "clock.fill",
                workoutID: endurance.id
            ))
        }

        return records
    }
}
