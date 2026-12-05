import XCTest

final class WorkoutSmokeTests: XCTestCase {
    func testManualWorkoutSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let preview = app.buttons["previewWorkout"]
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["trainingDashboard"].exists)
        capture("01 Training dashboard", in: app)
        preview.tap()
        XCTAssertTrue(app.staticTexts["workoutPreview"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["previewExerciseSequence"].label.contains("Dumbbell row"))
        XCTAssertTrue(app.staticTexts["Target: 8 reps"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["activeExercise"].exists)
        let begin = app.buttons["beginWorkout"]
        XCTAssertTrue(begin.isHittable)
        capture("02 Workout preview", in: app)
        begin.tap()
        XCTAssertTrue(app.staticTexts["activeExercise"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["activeCoachCue"].firstMatch.exists)
        let add = app.buttons["addRep"]
        reveal(add, in: app)
        add.tap()
        add.tap()
        capture("03 Active set", in: app)
        let save = app.buttons["saveSet"]
        reveal(save, in: app)
        save.tap()
        let coachAfterSet = app.staticTexts["savedSetCoachCue"]
        // Label-based coach cue has a stable accessibility identifier.
        XCTAssertTrue(coachAfterSet.exists || app.descendants(matching: .any)["savedSetCoachCue"].exists)
        let count = app.staticTexts["recordedSetCount"]
        reveal(count, in: app)
        XCTAssertEqual(count.label, "1 recorded sets")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.navigationBars["Coaich"].waitForExistence(timeout: 30))
        let restored = app.staticTexts["recordedSetCount"]
        reveal(restored, in: app)
        XCTAssertEqual(restored.label, "1 recorded sets")
        XCTAssertTrue(app.staticTexts["2 reps"].exists)
        let review = app.buttons["reviewWorkout"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        let coach = app.buttons["coachWorkoutFromReview"]
        XCTAssertTrue(coach.waitForExistence(timeout: 10))
        capture("04 Workout review", in: app)
        coach.tap()
        XCTAssertTrue(app.buttons["copyCoachingPrompt"].waitForExistence(timeout: 10))
        capture("05 Form coaching", in: app)
        // No Apple Health writes or device permission requests in this test.
    }
    private func capture(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.exists && element.isHittable)
    }
}
