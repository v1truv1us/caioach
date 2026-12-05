import XCTest
@testable import WorkoutCore
final class ExchangeTests: XCTestCase {
    func testWatchResultsMatchOnlyOneRequest() {
        let request = WatchSetRequest(exerciseID: "curl")
        XCTAssertTrue(WatchSetResult(requestID: request.id, reps: 12).matches(request))
        XCTAssertFalse(WatchSetResult(requestID: UUID(), reps: 12).matches(request))
        XCTAssertFalse(WatchSetResult(requestID: request.id, reps: -1).matches(request))
    }
    func testSyntheticLegacyImport() throws {
        let data = Data("""
        [{"id":"11111111-1111-4111-8111-111111111111","schema":2,"startedAt":"2025-01-01T10:00:00Z","endedAt":"2025-01-01T11:00:00Z","items":[{"movementId":"plank","prescribed":{"dose":{"kind":"time","perSide":false}},"sets":[{"reps":40,"loadKg":null,"checkedAt":"2025-01-01T10:10:00Z"},{"reps":40,"loadKg":null,"checkedAt":null}]}],"cardio":{"minutes":10}}]
        """.utf8)
        let records = try LegacyImport.decode(data)
        XCTAssertEqual(records.first?.sets.count, 1)
        XCTAssertEqual(records.first?.sets.first?.displayDose, "40 s")
        XCTAssertEqual(records.first?.legacyCardioMinutes, 10)
        var archive = WorkoutArchive()
        XCTAssertEqual(archive.mergeCompleted(records), 1)
        XCTAssertEqual(archive.mergeCompleted(records), 0)
        XCTAssertTrue(archive.isValid())
    }
}
