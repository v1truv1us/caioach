import XCTest

final class WorkoutSmokeTests: XCTestCase {
    func testManualWorkoutSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let begin = app.buttons["beginWorkout"]
        XCTAssertTrue(begin.waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["trainingDashboard"].exists)
        capture("01 Training dashboard", in: app)
        begin.tap()
        XCTAssertTrue(app.staticTexts["activeExercise"].waitForExistence(timeout: 10))
        let add = app.buttons["addRep"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        add.tap()
        capture("02 Active set", in: app)
        let save = app.buttons["saveSet"]
        reveal(save, in: app)
        save.tap()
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
        capture("03 Workout review", in: app)
        coach.tap()
        XCTAssertTrue(app.buttons["copyCoachingPrompt"].waitForExistence(timeout: 10))
        capture("04 Form coaching", in: app)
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
