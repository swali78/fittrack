import SwiftUI
import MapKit

/// Segment discovery + leaderboard browser (PRD 6.3 / 8.1 Tab 3).
/// Backed by SegmentService — currently a local stub seeded with sample segments until the
/// PostGIS backend (Phase 3) is wired in. Swapping the data source does not change this view.
struct ExploreView: View {
    @EnvironmentObject private var location: LocationManager
    @Environment(\.formatters) private var fmt
    @State private var segments: [Segment] = SegmentService.sampleSegments
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Map(position: $camera) {
                        ForEach(segments) { seg in
                            Annotation(seg.name, coordinate: seg.start) {
                                Image(systemName: "flag.checkered")
                                    .font(.caption)
                                    .padding(6)
                                    .background(Theme.accent, in: Circle())
                                    .foregroundStyle(Theme.background)
                            }
                        }
                    }
                    .mapStyle(.standard)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))

                    Text("Segments Near You")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)

                    ForEach(segments) { seg in
                        NavigationLink {
                            SegmentLeaderboardView(segment: seg)
                        } label: {
                            segmentRow(seg)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .navigationTitle("Explore")
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private func segmentRow(_ seg: Segment) -> some View {
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(seg.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    HStack(spacing: 12) {
                        Label(fmt.distance(seg.distance), systemImage: "arrow.left.and.right")
                        Label(fmt.elevation(seg.elevationGain), systemImage: "mountain.2")
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
