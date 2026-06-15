import SwiftUI
import SwiftData

struct HomeView: View {
    var onStart: () -> Void

    @Environment(\.formatters) private var fmt
    @EnvironmentObject private var profile: UserProfileStore
    @Query(sort: \Workout.startedAt, order: .reverse) private var workouts: [Workout]

    private var weekTotals: StatsCalculator.Totals { StatsCalculator.totalsThisWeek(workouts) }
    private var records: [PersonalRecord] { PersonalRecords.compute(from: workouts, formatters: fmt) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    weeklyRings
                    if let latest = workouts.first {
                        latestCard(latest)
                    }
                    if !records.isEmpty {
                        prCarousel
                    }
                    Spacer(minLength: 80)
                }
                .padding(.horizontal, 16)
            }
            .background(Theme.background)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { startButton }
            .navigationTitle("FitTrack")
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Welcome back")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                Text(profile.displayName)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
        }
        .padding(.top, 8)
    }

    private var weeklyRings: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("THIS WEEK")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                HStack {
                    StatBlock(value: fmt.distance(weekTotals.distance, decimals: 1), label: "Distance", emphasize: true)
                    Spacer()
                    StatBlock(value: fmt.duration(weekTotals.duration), label: "Time")
                    Spacer()
                    StatBlock(value: fmt.elevation(weekTotals.elevationGain), label: "Elevation")
                }
            }
        }
    }

    private func latestCard(_ w: Workout) -> some View {
        NavigationLink {
            WorkoutDetailView(workout: w)
        } label: {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    RouteMapView(coordinates: w.coordinates, interactive: false)
                        .frame(height: 150)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: Theme.cardRadius, topTrailingRadius: Theme.cardRadius))
                        .allowsHitTesting(false)
                    HStack {
                        Label(w.activityType.displayName, systemImage: w.activityType.symbolName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                        Spacer()
                        Text(w.startedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(12)
                    HStack {
                        StatBlock(value: fmt.distance(w.distance), label: "Distance")
                        Spacer()
                        StatBlock(value: fmt.duration(w.duration), label: "Time")
                        Spacer()
                        StatBlock(value: fmt.pace(w.averagePaceSecPerKm), label: "Pace")
                    }
                    .padding([.horizontal, .bottom], 12)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var prCarousel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Personal Records")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(records) { pr in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: pr.symbol)
                                .foregroundStyle(Theme.accent)
                            Text(pr.value)
                                .font(.stat(20))
                                .foregroundStyle(Theme.textPrimary)
                            Text(pr.title)
                                .font(.caption2)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(14)
                        .frame(width: 140, alignment: .leading)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
    }

    private var startButton: some View {
        Button(action: onStart) {
            Label("Start Activity", systemImage: "play.fill")
        }
        .buttonStyle(PrimaryButtonStyle())
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
