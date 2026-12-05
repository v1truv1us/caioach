import Foundation
import XCTest
@testable import WorkoutCore

final class WorkoutGuidanceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let curl = Catalog.exercises.first { $0.id == "curl" }!

    private func saved(_ id: String = "curl", reps: Int, kg: Double?, daysAgo: TimeInterval = 1) -> CompletedSet {
        .init(exerciseID: id, reps: reps, resistanceKg: kg, completedAt: now.addingTimeInterval(-daysAgo * 86400))
    }

    private func finished(_ sets: [CompletedSet]) -> WorkoutSession {
        var session = WorkoutSession()
        session.sets = sets
        session.endedAt = now
        return session
    }

    private func guidance(reps: Int = 10, previous: [CompletedSet], current: WorkoutSession = .init()) -> WorkoutRecommendation {
        WorkoutGuidance.recommendation(for: .init(exerciseID: "curl", reps: reps, restSeconds: 75),
                                       exercise: curl, sessions: [finished(previous)], current: current, now: now)
    }

    func testReusesOnlyExactExerciseAndKeepsPlanTargets() {
        let result = guidance(previous: [saved(reps: 12, kg: 10), saved("row", reps: 20, kg: 42, daysAgo: 0)])
        XCTAssertEqual(result.targetReps, 10)
        XCTAssertEqual(result.restSeconds, 75)
        XCTAssertEqual(result.resistanceKg, 10)
        XCTAssertEqual(result.lastReps, 12)
        XCTAssertFalse(result.cue.isEmpty)
    }

    func testMostRecentCurrentSetBelowTargetShowsReferenceOnly() {
        var current = WorkoutSession()
        current.sets = [saved(reps: 7, kg: 10, daysAgo: 0)]
        let result = guidance(previous: [saved(reps: 12, kg: 10)], current: current)
        XCTAssertEqual(result.lastReps, 7)
        XCTAssertEqual(result.lastResistanceKg, 10)
        XCTAssertNil(result.resistanceKg)
        XCTAssertTrue(result.explanation.contains("felt hard"))
    }

    func testNoGuessForUnknownStaleFutureOrUnilateralLoads() {
        var oneSide = saved(reps: 10, kg: 25)
        oneSide.side = .left
        let result = guidance(previous: [oneSide, saved(reps: 10, kg: 50, daysAgo: 91),
                                         saved(reps: 20, kg: 60, daysAgo: -1)])
        XCTAssertNil(result.resistanceKg)
        XCTAssertNil(result.lastResistanceKg)
        XCTAssertTrue(result.explanation.contains("Start light"))
    }

    func testBodyweightTimedAndQuickWorkoutsHaveNoPrescribedLoad() {
        let squat = Catalog.exercises.first { $0.id == "squat" }!
        let plank = Catalog.exercises.first { $0.id == "plank" }!
        let empty = WorkoutSession()
        let body = WorkoutGuidance.recommendation(for: .init(exerciseID: "squat", reps: 12),
            exercise: squat, sessions: [], current: empty, now: now)
        XCTAssertEqual(body.targetReps, 12)
        XCTAssertNil(body.resistanceKg)
        XCTAssertTrue(body.explanation.contains("bodyweight"))
        let time = WorkoutGuidance.recommendation(for: nil, exercise: plank, sessions: [], current: empty, now: now)
        XCTAssertNil(time.targetReps)
        XCTAssertTrue(time.explanation.contains("time target"))
        let quick = WorkoutGuidance.recommendation(for: .init(exerciseID: "bench", reps: 1),
            exercise: curl, sessions: [finished([saved(reps: 10, kg: 10)])], current: empty, now: now)
        XCTAssertNil(quick.targetReps)
        XCTAssertNil(quick.resistanceKg)
        XCTAssertEqual(quick.lastResistanceKg, 10)
    }

    func testOptionalPlanWeightWorksAndLegacyPlanStillDecodes() throws {
        let old = Data(#"{"schemaVersion":1,"name":"Legacy","sets":[{"exerciseID":"curl","reps":10,"restSeconds":60}]}"#.utf8)
        let decoded = try JSONDecoder().decode(CoachPlan.self, from: old)
        XCTAssertTrue(decoded.validate())
        XCTAssertNil(decoded.sets.first?.suggestedResistanceKg)
        let prescription = SetPrescription(exerciseID: "curl", reps: 10, suggestedResistanceKg: 7.5)
        let result = WorkoutGuidance.recommendation(for: prescription, exercise: curl, sessions: [],
            current: .init(), now: now)
        XCTAssertEqual(result.resistanceKg, 7.5)
        XCTAssertTrue(result.explanation.contains("your plan"))
        XCTAssertFalse(CoachPlan(name: "Bad", sets: [.init(exerciseID: "curl", reps: 10,
            suggestedResistanceKg: -.infinity)]).validate())
    }

    func testStarterPlanIsValidAndDoesNotInventLoads() {
        XCTAssertTrue(WorkoutGuidance.starterPlan.validate())
        XCTAssertEqual(WorkoutGuidance.starterPlan.sets.map(\.exerciseID), ["squat", "squat", "pushup", "pushup", "row", "row"])
        XCTAssertTrue(WorkoutGuidance.starterPlan.sets.allSatisfy { $0.suggestedResistanceKg == nil })
    }

    func testAfterSetIsConditionalAndDoesNotRecommendAnAutomaticIncrease() {
        let logged = saved(reps: 8, kg: 12)
        XCTAssertTrue(WorkoutGuidance.afterSet(logged, targetReps: 10, hasNextSet: true).contains("If that set felt too hard"))
        XCTAssertTrue(WorkoutGuidance.afterSet(logged, targetReps: 8, hasNextSet: true).contains("no need to add weight"))
        XCTAssertTrue(WorkoutGuidance.afterSet(logged, targetReps: nil, hasNextSet: false).contains("before you finish"))
    }
}
