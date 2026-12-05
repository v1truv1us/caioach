import XCTest
@testable import WorkoutCore
final class SensorAgreementTests: XCTestCase {
    func testOneToOneCorrelation() {
        let start = Date(timeIntervalSince1970: 100)
        let p = [start, start.addingTimeInterval(1), start.addingTimeInterval(2)]
        let w = [start.addingTimeInterval(0.1), start.addingTimeInterval(0.2), start.addingTimeInterval(1.1), start.addingTimeInterval(5)]
        let agreement = SensorAgreement.compare(primary: p, secondary: w)
        XCTAssertEqual(agreement.primary, 3)
        XCTAssertEqual(agreement.secondary, 4)
        XCTAssertEqual(agreement.matched, 2)
        XCTAssertEqual(agreement.unmatchedPrimary, 1)
        XCTAssertEqual(agreement.unmatchedSecondary, 2)
    }
    func testCoachExportOmitsLegacyRawPayload() {
        var session = WorkoutSession()
        session.legacySourceJSON = Data("private source record".utf8)
        XCTAssertTrue(session.append(.init(exerciseID: "curl", reps: 12)))
        let results = CoachResults(sessions: [session])
        XCTAssertNil(results.sessions.first?.legacySourceJSON)
        XCTAssertNotNil(session.legacySourceJSON)
        XCTAssertEqual(results.sessions.first?.sets.first?.reps, 12)
    }
}
