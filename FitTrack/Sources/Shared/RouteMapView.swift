import SwiftUI
import MapKit

/// Reusable map that renders a route polyline. Used live (follows user) and static (workout detail).
struct RouteMapView: View {
    var coordinates: [CLLocationCoordinate2D]
    var follow: Bool = false
    var interactive: Bool = true
    var mapStyle: MapStyle = .standard(elevation: .realistic)

    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $camera, interactionModes: interactive ? .all : []) {
            if coordinates.count > 1 {
                MapPolyline(coordinates: coordinates)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let start = coordinates.first {
                Annotation("Start", coordinate: start) {
                    Circle().fill(Theme.good).frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }
            }
            if follow {
                UserAnnotation()
            } else if let end = coordinates.last, coordinates.count > 1 {
                Annotation("Finish", coordinate: end) {
                    Circle().fill(Theme.danger).frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }
            }
        }
        .mapStyle(mapStyle)
        .onChange(of: coordinates.count) { _, _ in
            if follow, let last = coordinates.last {
                withAnimation(.easeInOut(duration: 0.6)) {
                    camera = .region(MKCoordinateRegion(
                        center: last,
                        latitudinalMeters: 600,
                        longitudinalMeters: 600
                    ))
                }
            } else if !follow {
                fitRoute()
            }
        }
        .onAppear { if !follow { fitRoute() } }
    }

    private func fitRoute() {
        guard let region = coordinates.boundingRegion() else { return }
        camera = .region(region)
    }
}

extension Array where Element == CLLocationCoordinate2D {
    /// A region that comfortably frames all coordinates.
    func boundingRegion(paddingFactor: Double = 1.4) -> MKCoordinateRegion? {
        guard !isEmpty else { return nil }
        let lats = map(\.latitude)
        let lons = map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return nil }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: Swift.max((maxLat - minLat) * paddingFactor, 0.005),
            longitudeDelta: Swift.max((maxLon - minLon) * paddingFactor, 0.005)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}
