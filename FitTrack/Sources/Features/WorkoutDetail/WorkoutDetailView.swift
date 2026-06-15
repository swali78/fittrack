import SwiftUI
import Charts

/// Post-workout summary + full detail (PRD 6.2 / 8.2 — map, stat grid, elevation chart, splits).
struct WorkoutDetailView: View {
    let workout: Workout
    var isSummary: Bool = false

    @Environment(\.formatters) private var fmt
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                RouteMapView(coordinates: workout.coordinates, interactive: false)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))

                if isSummary {
                    Text("Activity Saved")
                        .font(.title2.bold())
                        .foregroundStyle(Theme.accent)
                }

                statGrid
                if !workout.points.isEmpty { elevationChart }
                if !workout.splits.isEmpty { splitsTable }
                Spacer(minLength: 20)
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(workout.activityType.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            if isSummary {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(Theme.accent)
                }
            }
        }
    }

    private var statGrid: some View {
        let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: columns, spacing: 16) {
            StatBlock(value: fmt.distance(workout.distance), label: "Distance", emphasize: true)
            StatBlock(value: fmt.duration(workout.duration), label: "Time")
            StatBlock(
                value: workout.activityType.usesSpeedInsteadOfPace
                    ? fmt.speed(workout.averageSpeedKmh)
                    : fmt.pace(workout.averagePaceSecPerKm),
                label: workout.activityType.usesSpeedInsteadOfPace ? "Avg Speed" : "Avg Pace"
            )
            StatBlock(value: fmt.elevation(workout.elevationGain), label: "Elev Gain")
            StatBlock(value: fmt.elevation(workout.elevationLoss), label: "Elev Loss")
            StatBlock(value: "\(Int(workout.calories))", label: "Calories")
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    private var elevationChart: some View {
        let pts = workout.points.sorted { $0.timestamp < $1.timestamp }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Elevation Profile").font(.headline).foregroundStyle(Theme.textPrimary)
            Chart(pts) { p in
                AreaMark(
                    x: .value("Distance", p.cumulativeDistance / fmt.unit.metresPerUnit),
                    y: .value("Elevation", p.altitude)
                )
                .foregroundStyle(
                    LinearGradient(colors: [Theme.accent.opacity(0.4), Theme.accent.opacity(0.02)],
                                   startPoint: .top, endPoint: .bottom)
                )
                LineMark(
                    x: .value("Distance", p.cumulativeDistance / fmt.unit.metresPerUnit),
                    y: .value("Elevation", p.altitude)
                )
                .foregroundStyle(Theme.accent)
                .interpolationMethod(.catmullRom)
            }
            .chartXAxisLabel("\(fmt.unit.shortDistance)")
            .chartYAxisLabel("m")
            .frame(height: 160)
            .padding(12)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
    }

    private var splitsTable: some View {
        let splits = workout.splits.sorted { $0.index < $1.index }
        let slowest = splits.map(\.paceSecPerKm).max() ?? 1
        let fastest = splits.map(\.paceSecPerKm).min() ?? 1
        return VStack(alignment: .leading, spacing: 8) {
            Text("Splits").font(.headline).foregroundStyle(Theme.textPrimary)
            VStack(spacing: 0) {
                ForEach(splits) { split in
                    HStack {
                        Text("\(split.index)")
                            .font(.stat(15)).foregroundStyle(Theme.textSecondary).frame(width: 28, alignment: .leading)
                        // Pace heat-bar: lime = fastest, dim = slowest.
                        GeometryReader { geo in
                            let frac = heatFraction(split.paceSecPerKm, fastest: fastest, slowest: slowest)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Theme.accent.opacity(0.25 + 0.6 * frac))
                                .frame(width: Swift.max(20, geo.size.width * frac))
                        }
                        .frame(height: 16)
                        Spacer()
                        Text(fmt.pace(split.paceSecPerKm)).font(.stat(15)).foregroundStyle(Theme.textPrimary)
                            .frame(width: 90, alignment: .trailing)
                        Text(fmt.elevation(split.elevationDelta)).font(.caption)
                            .foregroundStyle(Theme.textSecondary).frame(width: 56, alignment: .trailing)
                    }
                    .padding(.vertical, 8)
                    if split.index != splits.count { Divider().overlay(Theme.surfaceElevated) }
                }
            }
            .padding(12)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
    }

    /// 1.0 = fastest split, 0.0 = slowest.
    private func heatFraction(_ pace: Double, fastest: Double, slowest: Double) -> Double {
        guard slowest > fastest else { return 1 }
        return 1 - ((pace - fastest) / (slowest - fastest))
    }
}
