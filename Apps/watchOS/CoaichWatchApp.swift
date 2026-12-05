import SwiftUI
import CoreMotion
import WatchKit
import WorkoutCore

@main struct CoaichWatchApp: App {
    var body: some Scene { WindowGroup { WatchWorkoutView() } }
}
struct WatchWorkoutView: View {
    @StateObject private var tracker = WristTracker()
    var body: some View {
        ScrollView {
            VStack {
                Text("Coaich").font(.headline)
                Text("Curl experiment").font(.caption)
                Text("\(tracker.reps)").font(.system(size: 48, weight: .bold, design: .rounded))
                HStack {
                    Button("-") { tracker.reps = max(0, tracker.reps - 1) }
                    Button("+") { tracker.reps += 1 }
                }
                Button(tracker.running ? "Stop" : "Start motion") {
                    if tracker.running { tracker.stop() } else { tracker.start() }
                }
                Text(tracker.status).font(.caption2)
                Button("Reset") { tracker.stop(); tracker.reps = 0 }
            }
        }.onDisappear { tracker.stop() }
    }
}
final class WristTracker: ObservableObject {
    @Published var reps = 0
    @Published var running = false
    @Published var status = "Manual counting available"
    private let motion = CMMotionManager()
    private var detector = CycleDetector(high: 0.8, low: -0.2, minDuration: 0.25)
    func start() {
        guard motion.isDeviceMotionAvailable else { status = "Motion unavailable"; return }
        detector.reset(); running = true
        status = "Experimental: wrist orientation must be calibrated"
        motion.deviceMotionUpdateInterval = 0.05
        motion.startDeviceMotionUpdates(to: .main) { [weak self] sample, error in
            guard let self, self.running else { return }
            if error != nil { self.stop(); self.status = "Motion interrupted"; return }
            guard let sample else { return }
            if self.detector.ingest(sample.gravity.y, at: sample.timestamp) {
                self.reps += 1
                WKInterfaceDevice.current().play(.click)
            }
        }
    }
    func stop() { running = false; motion.stopDeviceMotionUpdates(); detector.reset() }
}
