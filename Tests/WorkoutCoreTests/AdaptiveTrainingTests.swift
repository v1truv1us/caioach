import Foundation
import XCTest
@testable import WorkoutCore

final class AdaptiveTrainingTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let row = Catalog.exercises.first { $0.id == "row" }!
    private let squat = Catalog.exercises.first { $0.id == "squat" }!

    private func set(_ id: String = "row", reps: Int = 8, target: Int? = 8, load: Double? = 10,
                     effort: TrainingEffort? = .easy, minute: Int = 1) -> CompletedSet {
        var result = CompletedSet(exerciseID: id, reps: reps, resistanceKg: load,
                                  completedAt: now.addingTimeInterval(Double(-60 * minute)))
        result.plannedRepTarget = target
        result.trainingEffort = effort
        return result
    }

    private func finished(_ sets: [CompletedSet], daysAgo: Double = 0) -> WorkoutSession {
        var session = WorkoutSession()
        session.endedAt = now.addingTimeInterval(-86_400 * daysAgo)
        session.sets = sets
        return session
    }

    func testProfilesProduceValidDifferentEquipmentAndTimePlans() {
        let body = TrainingProfile(goal: .consistency, equipment: .bodyweight,
                                   experience: .new, daysPerWeek: 2, minutesPerSession: 15)
        let dumbbells = TrainingProfile(goal: .strength, equipment: .dumbbells,
                                        experience: .regular, daysPerWeek: 3, minutesPerSession: 35)
        let a = AdaptiveTraining.makePlan(profile: body, sessions: [], now: now)
        let b = AdaptiveTraining.makePlan(profile: dumbbells, sessions: [], now: now)
        XCTAssertTrue(a.validate())
        XCTAssertTrue(b.validate())
        XCTAssertEqual(a.sets.count, 4)
        XCTAssertEqual(b.sets.count, 9)
        XCTAssertEqual(a.sets.first?.exerciseID, "squat")
        XCTAssertEqual(b.sets.first?.exerciseID, "goblet-squat")
        XCTAssertNotEqual(a.sets.first?.reps, b.sets.first?.reps)
        XCTAssertTrue(b.sets.allSatisfy { $0.suggestedResistanceKg == nil })
        let c = AdaptiveTraining.makePlan(profile: dumbbells, sessions: [finished([set()])], now: now)
        XCTAssertTrue(c.validate())
        XCTAssertEqual(c.sets.first?.exerciseID, "romanian-deadlift")
    }

    func testTwoEasyWorkingSetsIncreaseRepsOnlyAndPlanUsesEvidence() {
        let history = [finished([set(minute: 2), set()])]
        let next = AdaptiveTraining.nextStep(exercise: row, targetReps: 8, sessions: history, now: now)
        XCTAssertEqual(next?.targetReps, 9)
        XCTAssertEqual(next?.resistanceKg, 10)
        let p = TrainingProfile(equipment: .dumbbells)
        let plan = AdaptiveTraining.makePlan(profile: p, sessions: history, now: now)
        let rows = plan.sets.filter { $0.exerciseID == "row" }
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allSatisfy { $0.reps == 9 && $0.suggestedResistanceKg == 10 })
        XCTAssertTrue(rows.first?.guidanceNote?.contains("same weight") == true)
    }

    func testNoProgressionForMissingEffortDifferentLoadsOrUnplannedSets() {
        for sets in [[set()], [set(minute: 2), set(effort: nil)],
                     [set(minute: 2), set(load: 15)],
                     [set(minute: 3), set(minute: 2), set(load: 15)]] {
            let next = AdaptiveTraining.nextStep(exercise: row, targetReps: 8,
                                                  sessions: [finished(sets)], now: now)
            XCTAssertEqual(next?.targetReps, 8)
            XCTAssertNil(next?.resistanceKg)
        }
        let noPlan = [finished([set(target: nil, minute: 2), set(target: nil)])]
        XCTAssertNil(AdaptiveTraining.nextStep(exercise: row, targetReps: 8, sessions: noPlan, now: now))
    }

    func testHardOrShortSessionLowersRepTargetWithoutCopyingWeight() {
        let history = [finished([set(minute: 2), set(reps: 7, effort: .tooHard)])]
        let next = AdaptiveTraining.nextStep(exercise: row, targetReps: 8, sessions: history, now: now)
        XCTAssertEqual(next?.targetReps, 7)
        XCTAssertNil(next?.resistanceKg)
        let plan = AdaptiveTraining.makePlan(profile: .init(equipment: .dumbbells), sessions: history, now: now)
        let target = plan.sets.first { $0.exerciseID == "row" }
        let active = WorkoutGuidance.recommendation(for: target, exercise: row, sessions: history,
                                                     current: .init(), now: now)
        XCTAssertEqual(active.targetReps, 7)
        XCTAssertNil(active.resistanceKg)
        XCTAssertNotNil(active.lastResistanceKg)
    }

    func testBodyweightCanProgressWithoutInventingLoad() {
        let history = [finished([set("squat", load: nil, minute: 2), set("squat", load: nil)])]
        let next = AdaptiveTraining.nextStep(exercise: squat, targetReps: 8, sessions: history, now: now)
        XCTAssertEqual(next?.targetReps, 9)
        XCTAssertNil(next?.resistanceKg)
    }

    func testProgressOnlyUsesRecentFinishedSessions() {
        let old = finished([set()], daysAgo: 40)
        var active = WorkoutSession()
        active.sets = [set(minute: 2), set()]
        XCTAssertNil(AdaptiveTraining.nextStep(exercise: row, targetReps: 8, sessions: [old, active], now: now))
        let finishedNow = finished([set()])
        XCTAssertEqual(AdaptiveTraining.weeklyCompleted(sessions: [finishedNow, finishedNow, active, old], now: now), 1)
    }

    func testOldSetsStillDecodeAndEffortRoundTrips() throws {
        let initial = set()
        let data = try JSONEncoder().encode(initial)
        let restored = try JSONDecoder().decode(CompletedSet.self, from: data)
        XCTAssertEqual(restored.trainingEffort, .easy)
        XCTAssertEqual(restored.plannedRepTarget, 8)
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        fields.removeValue(forKey: "trainingEffort")
        fields.removeValue(forKey: "plannedRepTarget")
        let old = try JSONSerialization.data(withJSONObject: fields)
        let imported = try JSONDecoder().decode(CompletedSet.self, from: old)
        XCTAssertTrue(imported.isValid)
        XCTAssertNil(imported.trainingEffort)
    }
}
