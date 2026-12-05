import Foundation
import XCTest
@testable import WorkoutCore

final class CoachingReviewTests: XCTestCase {
    func testReviewIsScopedAndSurvivesRoundTripAndArchive() throws {
        var archive = WorkoutArchive()
        XCTAssertTrue(archive.begin())
        let sessionID = archive.current.id
        let set = CompletedSet(exerciseID: "squat", reps: 8)
        XCTAssertTrue(archive.record(set))
        XCTAssertFalse(archive.setCoachingReview(sessionID: sessionID, setID: UUID(), feedback: "Wrong set"))
        XCTAssertTrue(archive.setCoachingReview(sessionID: sessionID, setID: set.id, feedback: "Own the descent"))
        XCTAssertTrue(archive.setCoachingReview(sessionID: sessionID, setID: nil, feedback: "Whole workout"))
        XCTAssertTrue(archive.finish())
        XCTAssertTrue(archive.startNew())
        let restored = try JSONDecoder().decode(WorkoutArchive.self, from: JSONEncoder().encode(archive))
        XCTAssertTrue(restored.isValid())
        XCTAssertEqual(restored.coachingReview(sessionID: sessionID, setID: set.id)?.feedback, "Own the descent")
        XCTAssertEqual(restored.coachingReview(sessionID: sessionID, setID: nil)?.feedback, "Whole workout")
        var edited = restored
        XCTAssertTrue(edited.setCoachingReview(sessionID: sessionID, setID: set.id, feedback: " "))
        XCTAssertNil(edited.coachingReview(sessionID: sessionID, setID: set.id))
        edited.deleteArchived(id: sessionID)
        XCTAssertNil(edited.coachingReview(sessionID: sessionID, setID: nil))
        XCTAssertTrue(edited.isValid())
    }

    func testLegacyArchiveWithoutReviewFieldAndPromptPrivacy() throws {
        let original = WorkoutArchive()
        let json = try JSONEncoder().encode(original)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        object.removeValue(forKey: "coachingReviews")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        XCTAssertTrue(try JSONDecoder().decode(WorkoutArchive.self, from: legacy).isValid())
        let set = CompletedSet(exerciseID: "squat", reps: 8, resistanceKg: 10)
        let prompt = CoachingPrompt.make(sets: [set], exerciseHint: nil, question: "", pounds: false)
        XCTAssertTrue(prompt.contains("8 reps"))
        XCTAssertTrue(prompt.contains("10.0 kg"))
        XCTAssertFalse(prompt.contains(set.id.uuidString))
        XCTAssertFalse(prompt.contains(original.current.id.uuidString))
    }
}
