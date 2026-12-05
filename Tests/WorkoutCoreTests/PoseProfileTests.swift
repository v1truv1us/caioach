import XCTest
@testable import WorkoutCore
final class PoseProfileTests: XCTestCase {
    func testFullRepAndWrongPosture() throws {
        let profile = try XCTUnwrap(PoseProfile.forExercise("squat"))
        var counter = PoseRepCounter(profile: profile)
        for (angle,time) in [(170.0,0.0),(170,0.25),(140,0.4),(95,0.65),(130,0.85)] {
            XCTAssertFalse(counter.ingest(angle: angle, torso: 20, at: time))
        }
        XCTAssertTrue(counter.ingest(angle: 170, torso: 20, at: 1.1))
        XCTAssertNil(profile.signal(angle: 90, torsoFromVertical: 85))
    }
    func testDropoutAndFastSetupAreNotReps() throws {
        let profile = try XCTUnwrap(PoseProfile.forExercise("pushup"))
        var counter = PoseRepCounter(profile: profile)
        for (angle,time) in [(170.0,0.0),(170,0.25),(140,0.4),(90,0.7)] {
            XCTAssertFalse(counter.ingest(angle: angle, torso: 80, at: time))
        }
        XCTAssertFalse(counter.ingest(angle: nil, torso: nil, at: 0.8))
        XCTAssertFalse(counter.ingest(angle: 170, torso: 80, at: 1))
        XCTAssertFalse(counter.ingest(angle: 170, torso: 80, at: 1.25))
        XCTAssertFalse(counter.ingest(angle: 130, torso: 80, at: 1.3))
        XCTAssertFalse(counter.ingest(angle: 90, torso: 80, at: 1.35))
        XCTAssertFalse(counter.ingest(angle: 170, torso: 80, at: 1.6))
    }
}
