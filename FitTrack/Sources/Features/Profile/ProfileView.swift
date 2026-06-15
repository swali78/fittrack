import SwiftUI
import SwiftData

/// Profile tab: history feed, PRs, and settings (PRD 8.1 Tab 4).
struct ProfileView: View {
    @Environment(\.formatters) private var fmt
    @EnvironmentObject private var profile: UserProfileStore
    @Query(sort: \Workout.startedAt, order: .reverse) private var workouts: [Workout]
    @State private var showSettings = false

    private var records: [PersonalRecord] { PersonalRecords.compute(from: workouts, formatters: fmt) }
    private var allTime: StatsCalculator.Totals { StatsCalculator.totals(for: workouts) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    summary
                    if !records.isEmpty { prShelf }
                    historySection
                }
                .padding(16)
            }
            .background(Theme.background)
            .navigationTitle(profile.displayName)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill").foregroundStyle(Theme.accent)
                    }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }

    private var summary: some View {
        Card {
            HStack {
                StatBlock(value: "\(allTime.count)", label: "Activities", emphasize: true)
                Spacer()
                StatBlock(value: fmt.distance(allTime.distance, decimals: 0), label: "Total Distance")
                Spacer()
                StatBlock(value: fmt.elevation(allTime.elevationGain), label: "Total Climb")
            }
        }
    }

    private var prShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Personal Records").font(.headline).foregroundStyle(Theme.textPrimary)
            ForEach(records) { pr in
                HStack {
                    Image(systemName: pr.symbol).foregroundStyle(Theme.accent).frame(width: 28)
                    Text(pr.title).foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(pr.value).font(.stat(16)).foregroundStyle(Theme.textPrimary)
                }
                .padding(12)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("History").font(.headline).foregroundStyle(Theme.textPrimary)
            if workouts.isEmpty {
                emptyState
            } else {
                ForEach(workouts) { w in
                    NavigationLink {
                        WorkoutDetailView(workout: w)
                    } label: {
                        historyRow(w)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func historyRow(_ w: Workout) -> some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: w.activityType.symbolName)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.surfaceElevated, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(w.activityType.displayName).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    Text(w.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(fmt.distance(w.distance)).font(.stat(16)).foregroundStyle(Theme.textPrimary)
                    Text(fmt.duration(w.duration)).font(.caption).foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "figure.run.circle")
                .font(.system(size: 44)).foregroundStyle(Theme.textSecondary)
            Text("No activities yet").foregroundStyle(Theme.textPrimary)
            Text("Tap Start on the Home tab to record your first one.")
                .font(.caption).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
