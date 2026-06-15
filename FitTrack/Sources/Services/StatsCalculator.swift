import Foundation

/// Pure functions for workout analytics: splits, calories, and aggregate stats (PRD 6.2).
enum StatsCalculator {

    /// Estimate energy burned using the MET formula: kcal = MET * weightKg * hours (PRD 6.4 P1).
    static func calories(activityType: ActivityType, durationSeconds: TimeInterval, weightKg: Double) -> Double {
        let hours = durationSeconds / 3600.0
        return activityType.metValue * weightKg * hours
    }

    /// Build per-kilometre splits from the recorded samples (PRD 6.2 — splits table).
    static func computeSplits(samples: [LiveSample], splitLength: Double = 1000) -> [Split] {
        guard samples.count > 1 else { return [] }
        var splits: [Split] = []
        var index = 1
        var splitStartSample = samples[0]
        var threshold = splitLength

        for sample in samples where sample.cumulativeDistance >= threshold {
            let duration = sample.timestamp.timeIntervalSince(splitStartSample.timestamp)
            let dist = sample.cumulativeDistance - splitStartSample.cumulativeDistance
            let elevDelta = sample.altitude - splitStartSample.altitude
            splits.append(Split(index: index, distance: dist, duration: duration, elevationDelta: elevDelta))
            index += 1
            splitStartSample = sample
            threshold += splitLength
        }

        // Trailing partial split.
        if let last = samples.last, last.cumulativeDistance - splitStartSample.cumulativeDistance > 50 {
            let duration = last.timestamp.timeIntervalSince(splitStartSample.timestamp)
            let dist = last.cumulativeDistance - splitStartSample.cumulativeDistance
            let elevDelta = last.altitude - splitStartSample.altitude
            splits.append(Split(index: index, distance: dist, duration: duration, elevationDelta: elevDelta))
        }
        return splits
    }

    /// Aggregate totals over a set of workouts (PRD 6.2 — weekly stats summary).
    struct Totals {
        var distance: Double = 0
        var duration: TimeInterval = 0
        var elevationGain: Double = 0
        var count: Int = 0
    }

    static func totals(for workouts: [Workout]) -> Totals {
        workouts.reduce(into: Totals()) { acc, w in
            acc.distance += w.distance
            acc.duration += w.duration
            acc.elevationGain += w.elevationGain
            acc.count += 1
        }
    }

    static func totalsThisWeek(_ workouts: [Workout], now: Date = Date(), calendar: Calendar = .current) -> Totals {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start else {
            return Totals()
        }
        return totals(for: workouts.filter { $0.startedAt >= weekStart })
    }
}
