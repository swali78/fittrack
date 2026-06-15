import SwiftUI

/// Ranked leaderboard for a segment (PRD 8.2 — KOM/QOM crown, highlighted user row).
struct SegmentLeaderboardView: View {
    let segment: Segment
    @EnvironmentObject private var auth: AuthService
    @Environment(\.formatters) private var fmt
    @State private var entries: [LeaderboardEntry] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                ForEach(entries) { entry in
                    row(entry)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(segment.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task {
            entries = await SegmentService(client: auth.client).leaderboard(for: segment)
        }
    }

    private var header: some View {
        Card {
            HStack {
                StatBlock(value: fmt.distance(segment.distance), label: "Length")
                Spacer()
                StatBlock(value: fmt.elevation(segment.elevationGain), label: "Climb")
                Spacer()
                StatBlock(value: "\(entries.count)", label: "Athletes")
            }
        }
    }

    private func row(_ entry: LeaderboardEntry) -> some View {
        HStack(spacing: 12) {
            if entry.rank == 1 {
                Image(systemName: "crown.fill").foregroundStyle(Theme.accent)
            } else {
                Text("\(entry.rank)")
                    .font(.stat(16))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 22)
            }
            Circle().fill(Theme.surfaceElevated).frame(width: 32, height: 32)
                .overlay(Text(initials(entry.athleteName)).font(.caption2).foregroundStyle(Theme.textSecondary))
            Text(entry.athleteName)
                .font(.subheadline.weight(entry.isCurrentUser ? .bold : .regular))
                .foregroundStyle(entry.isCurrentUser ? Theme.accent : Theme.textPrimary)
            Spacer()
            Text(fmt.duration(entry.timeSeconds))
                .font(.stat(16))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(12)
        .background(
            entry.isCurrentUser ? Theme.accent.opacity(0.12) : Theme.surface,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(entry.isCurrentUser ? Theme.accent : .clear, lineWidth: 1)
        )
    }

    private func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined()
    }
}
