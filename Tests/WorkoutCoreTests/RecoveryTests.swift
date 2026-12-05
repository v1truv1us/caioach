import XCTest
@testable import WorkoutCore

final class RecoveryTests: XCTestCase {
    func testExplicitStartAndHealthReceiptRoundTrip() throws {
        var archive = WorkoutArchive()
        let start = Date()
        XCTAssertTrue(archive.begin(now: start))
        XCTAssertFalse(archive.begin(now: start))
        var timed = CompletedSet(exerciseID: "plank", reps: 0)
        timed.durationSeconds = 40
        XCTAssertTrue(archive.record(timed))
        XCTAssertTrue(archive.finish(now: start.addingTimeInterval(60)))
        let id = archive.current.id
        archive.markSavedToHealth(id)
        archive.markSavedToHealth(id)
        XCTAssertTrue(archive.wasSavedToHealth(id))
        let restored = try JSONDecoder().decode(WorkoutArchive.self, from: JSONEncoder().encode(archive))
        XCTAssertEqual(restored, archive)
        XCTAssertFalse(restored.isEmptyForRestore)
    }

    func testInvalidDoseAndPlanMismatch() {
        var archive = WorkoutArchive()
        var invalid = CompletedSet(exerciseID: "walk", reps: 0)
        invalid.distanceMeters = -1
        XCTAssertFalse(archive.record(invalid))
        invalid.distanceMeters = 100
        invalid.durationSeconds = 20
        XCTAssertFalse(archive.record(invalid))
        XCTAssertTrue(archive.apply(CoachPlan(name: "Test", sets: [.init(exerciseID: "curl", reps: 10)])))
        var wrongDose = CompletedSet(exerciseID: "curl", reps: 0)
        wrongDose.durationSeconds = 30
        XCTAssertFalse(archive.record(wrongDose))
    }
}
