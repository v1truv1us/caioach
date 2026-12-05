import XCTest
@testable import WorkoutCore
final class WorkoutTests: XCTestCase {
    func testSessionRoundTripAndDuplicate() throws {
        var session = WorkoutSession()
        let set = CompletedSet(exerciseID: "curl", reps: 12, resistanceKg: 10)
        XCTAssertTrue(session.append(set))
        XCTAssertFalse(session.append(set))
        XCTAssertFalse(session.append(.init(exerciseID: "curl", reps: -1)))
        XCTAssertEqual(try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(session)), session)
    }
    func testPlanValidation() {
        XCTAssertTrue(CoachPlan(name: "A", sets: [.init(exerciseID: "curl", reps: 12)]).validate())
        XCTAssertFalse(CoachPlan(name: "A", sets: [.init(exerciseID: "unknown", reps: 12)]).validate())
    }
    func testCycleAndMissingFrames() {
        var detector = CycleDetector(high: 150, low: 90)
        XCTAssertFalse(detector.ingest(170, at: 0))
        XCTAssertFalse(detector.ingest(80, at: 0.5))
        XCTAssertFalse(detector.ingest(110, at: 1))
        XCTAssertTrue(detector.ingest(170, at: 1.2))
        XCTAssertFalse(detector.ingest(80, at: 1.5))
        XCTAssertFalse(detector.ingest(nil, at: 1.6))
        XCTAssertFalse(detector.ingest(170, at: 2))
    }
}
