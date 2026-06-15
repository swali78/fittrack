import SwiftUI
import SwiftData
import CoreLocation

struct TrackView: View {
    @EnvironmentObject private var location: LocationManager
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var auth: AuthService
    @Environment(\.formatters) private var fmt
    @Environment(\.modelContext) private var context

    @StateObject private var recorder: WorkoutRecorder
    @State private var selectedActivity: ActivityType = .run
    @State private var heroMetric: HeroMetric = .time
    @State private var savedWorkout: Workout?
    @State private var showSummary = false
    @State private var holdProgress: CGFloat = 0

    enum HeroMetric: CaseIterable { case time, distance, pace }

    init() {
        // Recorder depends on the shared LocationManager; constructed lazily via a fresh instance
        // wired in onAppear since EnvironmentObject isn't available in init.
        _recorder = StateObject(wrappedValue: WorkoutRecorder(location: LocationManager()))
    }

    var body: some View {
        ZStack {
            RouteMapView(
                coordinates: recorder.samples.map(\.coordinate),
                follow: true
            )
            .ignoresSafeArea()

            VStack {
                gpsBadge
                Spacer()
                if recorder.state == .idle {
                    activityPicker
                }
                statsOverlay
                controls
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .onAppear { rewireRecorderIfNeeded() }
        .navigationBarHidden(true)
        .sheet(isPresented: $showSummary) {
            if let w = savedWorkout {
                NavigationStack { WorkoutDetailView(workout: w, isSummary: true) }
            }
        }
    }

    // MARK: - GPS badge

    private var gpsBadge: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(accuracyColor)
                .frame(width: 10, height: 10)
            Text(location.accuracyState.label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
            if profile.lowPowerMode {
                Image(systemName: "battery.25")
                    .font(.caption)
                    .foregroundStyle(Theme.warning)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.top, 8)
    }

    private var accuracyColor: Color {
        switch location.accuracyState {
        case .good: return Theme.good
        case .fair: return Theme.warning
        case .poor: return Theme.danger
        case .searching: return Theme.textSecondary
        }
    }

    // MARK: - Activity picker (idle only)

    private var activityPicker: some View {
        HStack(spacing: 10) {
            ForEach(ActivityType.allCases) { type in
                Button {
                    selectedActivity = type
                } label: {
                    Label(type.displayName, systemImage: type.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(
                            selectedActivity == type ? Theme.accent : Theme.surface,
                            in: Capsule()
                        )
                        .foregroundStyle(selectedActivity == type ? Theme.background : Theme.textPrimary)
                }
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - Stats overlay

    private var statsOverlay: some View {
        Card {
            VStack(spacing: 16) {
                // Hero metric — tap to cycle which stat is emphasised.
                Button {
                    withAnimation(.spring) {
                        heroMetric = HeroMetric.allCases[(HeroMetric.allCases.firstIndex(of: heroMetric)! + 1) % HeroMetric.allCases.count]
                    }
                } label: {
                    VStack(spacing: 2) {
                        Text(heroValue)
                            .font(.stat(60))
                            .foregroundStyle(Theme.accent)
                            .contentTransition(.numericText())
                        Text(heroLabel.uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .buttonStyle(.plain)

                HStack {
                    StatBlock(value: fmt.distance(recorder.distance), label: "Distance")
                    Spacer()
                    if selectedActivity.usesSpeedInsteadOfPace {
                        StatBlock(value: fmt.speed(recorder.currentSpeedKmh), label: "Speed")
                    } else {
                        StatBlock(value: fmt.pace(recorder.currentPaceSecPerKm), label: "Pace")
                    }
                    Spacer()
                    StatBlock(value: fmt.elevation(recorder.elevationGain), label: "Elev Gain")
                }
            }
        }
    }

    private var heroValue: String {
        switch heroMetric {
        case .time: return fmt.duration(recorder.elapsed)
        case .distance: return fmt.distance(recorder.distance)
        case .pace:
            return selectedActivity.usesSpeedInsteadOfPace
                ? fmt.speed(recorder.currentSpeedKmh)
                : fmt.pace(recorder.currentPaceSecPerKm)
        }
    }

    private var heroLabel: String {
        switch heroMetric {
        case .time: return "Elapsed"
        case .distance: return "Distance"
        case .pace: return selectedActivity.usesSpeedInsteadOfPace ? "Speed" : "Pace"
        }
    }

    // MARK: - Controls

    @ViewBuilder
    private var controls: some View {
        switch recorder.state {
        case .idle:
            Button {
                ensurePermissionAndStart()
            } label: {
                Label("Start \(selectedActivity.displayName)", systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())

        case .recording:
            HStack(spacing: 16) {
                circleButton(system: "pause.fill", tint: Theme.warning) { recorder.pause() }
                holdToStopButton
            }

        case .paused:
            HStack(spacing: 16) {
                circleButton(system: "play.fill", tint: Theme.accent) { recorder.resume() }
                holdToStopButton
            }
        }
    }

    private func circleButton(system: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.title2.bold())
                .foregroundStyle(Theme.background)
                .frame(width: 72, height: 72)
                .background(tint, in: Circle())
        }
    }

    /// Hold-to-stop prevents accidental ends mid-activity (PRD risk: never lose data).
    private var holdToStopButton: some View {
        ZStack {
            Circle().stroke(Theme.danger.opacity(0.3), lineWidth: 5).frame(width: 72, height: 72)
            Circle()
                .trim(from: 0, to: holdProgress)
                .stroke(Theme.danger, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 72, height: 72)
                .rotationEffect(.degrees(-90))
            Image(systemName: "stop.fill")
                .font(.title2.bold())
                .foregroundStyle(Theme.danger)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Circle())
        .gesture(
            LongPressGesture(minimumDuration: 1.0)
                .onChanged { _ in withAnimation(.linear(duration: 1.0)) { holdProgress = 1 } }
                .onEnded { _ in finishWorkout() }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 0).onEnded { _ in
                if holdProgress < 1 { withAnimation { holdProgress = 0 } }
            }
        )
        .overlay(alignment: .bottom) {
            Text("Hold to stop").font(.caption2).foregroundStyle(Theme.textSecondary).offset(y: 22)
        }
    }

    // MARK: - Actions

    private func ensurePermissionAndStart() {
        switch location.authorizationStatus {
        case .notDetermined:
            location.requestAuthorization()
        case .authorizedWhenInUse:
            location.requestAlwaysAuthorization()
            recorder.start(activityType: selectedActivity)
        case .authorizedAlways:
            recorder.start(activityType: selectedActivity)
        default:
            break // Settings deep-link handled in ProfileView.
        }
        location.setLowPowerMode(profile.lowPowerMode)
    }

    private func finishWorkout() {
        let workout = recorder.stopAndSave(context: context)
        holdProgress = 0
        if let workout {
            savedWorkout = workout
            showSummary = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            // Upload in the background; local save already succeeded so this is
            // best-effort (retried later via syncPending). Capture the id to avoid
            // passing the model across actors.
            let sync = WorkoutSyncService(client: auth.client)
            Task { try? await sync.upload(workout, context: context) }
        }
    }

    /// The recorder must observe the *shared* LocationManager from the environment.
    @State private var rewired = false
    private func rewireRecorderIfNeeded() {
        guard !rewired else { return }
        rewired = true
        recorder.rebind(to: location)
    }
}
