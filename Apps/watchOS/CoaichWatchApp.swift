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
    var body: some View {
        ScrollView {
            VStack {
                Text("Coaich").font(.headline)
                Button(runtime.active ? "End workout mode" : "Enable workout mode") {
                    if runtime.active { tracker.stop(); runtime.end() } else { runtime.start() }
                }.disabled(runtime.busy)
                Text(runtime.status).font(.caption2)
                Text(link.request?.exerciseID ?? "Curl experiment").font(.caption)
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
                Text("\(tracker.reps)").font(.system(size: 48, weight: .bold, design: .rounded))
                HStack {
                    Button("-") { tracker.reps = max(0, tracker.reps - 1) }
                    Button("+") { tracker.reps = min(1000, tracker.reps + 1) }
                }
                if tracker.running && !tracker.calibrated {
                    Button("Capture extended position") { tracker.captureStart() }
                    Button("Capture flexed position") { tracker.captureEnd() }.disabled(!tracker.hasStart)
                }
                Button(tracker.running ? "Stop" : "Start motion") {
                    if tracker.running { tracker.stop() } else { tracker.start() }
                }
                .disabled(link.request.map { activeRequest != $0 || $0.exerciseID != "curl" } ?? false)
                Text(tracker.status).font(.caption2)
                Button("Reset") { tracker.reset() }
            }
        }.onDisappear { if !runtime.active { tracker.stop() } }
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
