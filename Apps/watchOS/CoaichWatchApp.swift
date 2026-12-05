import SwiftUI
import CoreMotion
import WatchKit
import WorkoutCore

@main struct CoaichWatchApp: App {
    var body: some Scene { WindowGroup { WatchWorkoutView() } }
}
struct WatchWorkoutView: View {
    @StateObject private var tracker = WristTracker()
    @StateObject private var runtime = WatchWorkoutRuntime()
    @StateObject private var link = WatchLink()
    @State private var activeRequest: WatchSetRequest?
    private let mint = Color(red: 0.44, green: 0.86, blue: 0.71)
    private var movementName: String {
        guard let request = link.request else { return "Curl experiment" }
        return Catalog.exercises.first { $0.id == request.exerciseID }?.name ?? "Phone set"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 9) {
                Text(movementName)
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                ZStack {
                    Circle()
                        .strokeBorder(mint.opacity(tracker.running ? 0.9 : 0.35), lineWidth: 4)
                        .accessibilityHidden(true)
                    VStack(spacing: 0) {
                        Text(tracker.reps.formatted())
                            .font(.system(.largeTitle, design: .rounded).bold().monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                        Text("REPS").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 13)
                }
                .frame(width: 106, height: 106)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Repetitions")
                .accessibilityValue(tracker.reps.formatted())
                HStack {
                    Button { tracker.reps = max(0, tracker.reps - 1) } label: {
                        Image(systemName: "minus").accessibilityLabel("Remove rep")
                    }
                    Button { tracker.reps = min(1000, tracker.reps + 1) } label: {
                        Image(systemName: "plus").accessibilityLabel("Add rep")
                    }
                }
                Text(tracker.status).font(.caption2).multilineTextAlignment(.center)
                Button(runtime.active ? "End workout mode" : "Enable workout mode") {
                    if runtime.active { tracker.stop(); runtime.end() } else { runtime.start() }
                }.disabled(runtime.busy)
                Text(runtime.status).font(.caption2)
                Text(link.status).font(.caption2)
                if let request = link.request {
                    Button("Prepare phone set") {
                        tracker.reset(); activeRequest = request
                    }
                    if activeRequest == request {
                        Button("Send count to phone") {
                            tracker.stop(); link.submit(reps: tracker.reps, eventTimes: tracker.eventTimes, for: request)
                        }
                    }
                }
                if tracker.running && !tracker.calibrated {
                    Button("Capture extended position") { tracker.captureStart() }
                    Button("Capture flexed position") { tracker.captureEnd() }.disabled(!tracker.hasStart)
                }
                Button(tracker.running ? "Stop" : "Start motion") {
                    if tracker.running { tracker.stop() } else { tracker.start() }
                }
                .disabled(link.request.map { activeRequest != $0 || $0.exerciseID != "curl" } ?? false)
                Button("Reset") { tracker.reset() }
            }.padding(.horizontal, 6)
        }
        .tint(mint)
        .onDisappear { if !runtime.active { tracker.stop() } }
        .onChange(of: runtime.active) { _, active in if !active { tracker.stop() } }
        .onChange(of: link.request) { _, _ in tracker.reset(); activeRequest = nil }
    }
}
final class WristTracker: ObservableObject {
    @Published var reps = 0
    @Published var running = false
    @Published var status = "Manual counting available"
    private(set) var eventTimes: [Date] = []
    @Published private(set) var calibrated = false
    @Published private(set) var hasStart = false
    private var startVector: GravityVector?
    private var latest: GravityVector?
    private var calibration: WristCalibration?
    private let motion = CMMotionManager()
    private var detector = CycleDetector(high: 0.8, low: 0.2, minDuration: 0.25)
    func captureStart() {
        guard running, let latest else { status = "Wait for motion samples"; return }
        startVector = latest; hasStart = true; calibration = nil; calibrated = false
        detector.reset(); status = "Move to flexed position and capture it"
    }
    func captureEnd() {
        guard running, let startVector, let latest else { return }
        guard let value = WristCalibration(start: startVector, end: latest) else {
            status = "Positions too similar; try again"; return
        }
        calibration = value; calibrated = true; detector.reset()
        status = "Return to extended position, then begin reps"
    }
    func start() {
        guard motion.isDeviceMotionAvailable else { status = "Motion unavailable"; return }
        detector.reset(); running = true
        latest = nil; startVector = nil; calibration = nil; calibrated = false; hasStart = false
        status = "Hold extended position and capture it"
        motion.deviceMotionUpdateInterval = 0.05
        motion.startDeviceMotionUpdates(to: .main) { [weak self] sample, error in
            guard let self, self.running else { return }
            if error != nil { self.stop(); self.status = "Motion interrupted"; return }
            guard let sample else { return }
            let vector = GravityVector(x: sample.gravity.x, y: sample.gravity.y, z: sample.gravity.z)
            self.latest = vector
            guard let calibration = self.calibration else { return }
            if self.detector.ingest(calibration.signal(for: vector), at: sample.timestamp) {
                if self.reps < 1000 { self.reps += 1; if self.eventTimes.count < 1000 { self.eventTimes.append(Date()) } }
                WKInterfaceDevice.current().play(.click)
            }
        }
    }
    func reset() { stop(); reps = 0; eventTimes = [] }
    func stop() { running = false; motion.stopDeviceMotionUpdates(); detector.reset(); latest = nil; calibration = nil; startVector = nil; calibrated = false; hasStart = false }
}
