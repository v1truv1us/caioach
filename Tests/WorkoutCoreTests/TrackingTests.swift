import XCTest
@testable import WorkoutCore
final class TrackingTests: XCTestCase {
    func testPrimarySensorAndDuplicateFiltering() {
        var counter = SetCounter(primary: .camera)
        counter.start()
        let rep = RepCandidate(source: .camera, elapsed: 1, confidence: 0.9)
        XCTAssertTrue(counter.observe(rep))
        XCTAssertFalse(counter.observe(rep))
        XCTAssertFalse(counter.observe(.init(source: .watch, elapsed: 1.1, confidence: 0.99)))
        XCTAssertFalse(counter.observe(.init(source: .camera, elapsed: 1.1, confidence: 0.99)))
        XCTAssertEqual(counter.count, 1)
        counter.correct(to: 3)
        XCTAssertEqual(counter.finish(), 3)
        XCTAssertFalse(counter.observe(.init(source: .camera, elapsed: 4, confidence: 1)))
        counter.start()
        XCTAssertEqual(counter.count, 0)
    }
    func testInvalidSamples() {
        var counter = SetCounter(primary: .watch)
        counter.start()
        XCTAssertFalse(counter.observe(.init(source: .watch, elapsed: .nan, confidence: 1)))
        XCTAssertFalse(counter.observe(.init(source: .watch, elapsed: 1, confidence: 0.2)))
        XCTAssertFalse(counter.observe(.init(source: .watch, elapsed: 1, confidence: 2)))
        XCTAssertEqual(counter.count, 0)
    }
}
