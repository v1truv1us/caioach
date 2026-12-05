import XCTest
@testable import WorkoutCore
final class ArchiveTests: XCTestCase {
    func testHistoryAndPlanRecovery() throws {
        var archive = WorkoutArchive()
        XCTAssertTrue(archive.apply(CoachPlan(name: "A", sets: [.init(exerciseID: "curl", reps: 10, restSeconds: 90)])))
        XCTAssertFalse(archive.record(.init(exerciseID: "squat", reps: 10)))
        let now = Date()
        XCTAssertTrue(archive.record(.init(exerciseID: "curl", reps: 12), now: now))
        XCTAssertEqual(archive.restUntil, now.addingTimeInterval(90))
        XCTAssertFalse(archive.record(.init(exerciseID: "curl", reps: 10)))
        XCTAssertTrue(archive.finish(now: now))
        XCTAssertTrue(archive.startNew())
        XCTAssertEqual(archive.history.count, 1)
        XCTAssertEqual(archive.history[0].sets[0].reps, 12)
        XCTAssertEqual(try JSONDecoder().decode(WorkoutArchive.self, from: JSONEncoder().encode(archive)), archive)
        XCTAssertFalse(archive.startNew())
    }
}
