import XCTest

final class WorkoutSmokeTests: XCTestCase {
    func testManualWorkoutSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let begin = app.buttons["beginWorkout"]
        XCTAssertTrue(begin.waitForExistence(timeout: 30))
        begin.tap()
        let add = app.buttons["addRep"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        add.tap()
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
        // No Apple Health writes or device permission requests in this test.
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.exists && element.isHittable)
    }
}
