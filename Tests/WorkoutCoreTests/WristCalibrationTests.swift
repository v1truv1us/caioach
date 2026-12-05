import XCTest
@testable import WorkoutCore
final class WristCalibrationTests: XCTestCase {
    func testBothWristOrientations() throws {
        for direction in [-1.0, 1.0] {
            let start = GravityVector(x: direction, y: 0, z: 0)
            let end = GravityVector(x: 0, y: direction, z: 0)
            let calibration = try XCTUnwrap(WristCalibration(start: start, end: end))
            XCTAssertEqual(try XCTUnwrap(calibration.signal(for: start)), 1, accuracy: 0.0001)
            XCTAssertEqual(try XCTUnwrap(calibration.signal(for: end)), 0, accuracy: 0.0001)
            XCTAssertNil(calibration.signal(for: .init(x: .nan, y: 0, z: 0)))
            var counter = CycleDetector(high: 0.8, low: 0.2, minDuration: 0.25)
            XCTAssertFalse(counter.ingest(calibration.signal(for: start), at: 0))
            XCTAssertFalse(counter.ingest(calibration.signal(for: end), at: 0.4))
            XCTAssertTrue(counter.ingest(calibration.signal(for: start), at: 0.8))
        }
    }
    func testInsufficientExcursion() {
        let a = GravityVector(x: 1, y: 0, z: 0)
        XCTAssertNil(WristCalibration(start: a, end: a))
    }
}
