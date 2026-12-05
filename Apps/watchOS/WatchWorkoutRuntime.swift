import Foundation
import Combine
import HealthKit

/// Explicit workout mode keeps watchOS motion processing eligible for background
/// execution. The iPhone is the sole writer of the final Coaich workout record.
final class WatchWorkoutRuntime: NSObject, ObservableObject, HKWorkoutSessionDelegate {
    @Published private(set) var active = false
    @Published private(set) var busy = false
    @Published private(set) var status = "Foreground mode"
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    func start() {
        guard !active, !busy, HKHealthStore.isHealthDataAvailable() else { return }
        busy = true; status = "Requesting workout access"
        store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: []) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self else { return }
                guard success, self.store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
                    self.busy = false; self.status = error?.localizedDescription ?? "Workout permission unavailable"; return
                }
                do {
                    let config = HKWorkoutConfiguration()
                    config.activityType = .traditionalStrengthTraining
                    config.locationType = .indoor
                    let session = try HKWorkoutSession(healthStore: self.store, configuration: config)
                    let builder = session.associatedWorkoutBuilder()
                    session.delegate = self
                    builder.dataSource = HKLiveWorkoutDataSource(healthStore: self.store, workoutConfiguration: config)
                    self.session = session; self.builder = builder
                    let date = Date()
                    session.startActivity(with: date)
                    builder.beginCollection(withStart: date) { [weak self] success, error in
                        DispatchQueue.main.async {
                            guard let self, self.session === session else { return }
                            self.busy = false
                            if success { self.active = true; self.status = "Workout mode active" }
                            else { self.end(); self.status = error?.localizedDescription ?? "Could not begin collection" }
                        }
                    }
                } catch { self.busy = false; self.status = error.localizedDescription }
            }
        }
    }
    func end() {
        let oldSession = session
        let oldBuilder = builder
        session = nil; builder = nil
        active = false; busy = false
        oldSession?.end()
        // Never finishWorkout on watch; phone owns the canonical record.
        oldBuilder?.discardWorkout()
        status = "Workout mode ended; no watch workout saved"
    }
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            guard self.session === workoutSession else { return }
            if toState == .ended { self.end() }
        }
    }
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard self.session === workoutSession else { return }
            self.end(); self.status = error.localizedDescription
        }
    }
}
