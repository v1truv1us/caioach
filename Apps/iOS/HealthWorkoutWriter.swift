import Foundation
import Combine
import HealthKit
import WorkoutCore

@MainActor final class HealthWorkoutWriter: ObservableObject {
    @Published private(set) var busy = false
    @Published private(set) var status = ""
    private let store = HKHealthStore()
    func save(_ session: WorkoutSession) async {
        guard !busy, let end = session.endedAt, end > session.startedAt, !session.sets.isEmpty,
              HKHealthStore.isHealthDataAvailable() else { status = "No eligible finished workout"; return }
        busy = true; defer { busy = false }
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
            guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { status = "Workout sharing not authorized"; return }
            let workout = HKWorkout(activityType: .traditionalStrengthTraining, start: session.startedAt,
                end: end, duration: end.timeIntervalSince(session.startedAt), totalEnergyBurned: nil,
                totalDistance: nil, metadata: [HKMetadataKeySyncIdentifier: "coaich-\(session.id.uuidString)", HKMetadataKeySyncVersion: 1, HKMetadataKeyWorkoutBrandName: "Coaich"])
            try await store.save(workout)
            status = "Saved to Apple Health"
        } catch { status = "HealthKit: \(error.localizedDescription)" }
    }
}
