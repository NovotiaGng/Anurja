import XCTest

final class FlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AnurjaInMemoryStore", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    func testWalkthrough() {
        // Onboarding: Everyday Fitness, goal, about you, schedule, health check, privacy, plan.
        let begin = app.buttons["Begin your journey"]
        XCTAssertTrue(begin.waitForExistence(timeout: 8))
        begin.tap()
        XCTAssertTrue(app.staticTexts["How will you use Anurja?"].waitForExistence(timeout: 4))
        next()
        let goal = app.buttons["Get stronger"]
        XCTAssertTrue(goal.waitForExistence(timeout: 4))
        goal.tap()
        next()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        name.typeText("Asha\n")
        next()
        XCTAssertTrue(app.staticTexts["Your experience and schedule"].waitForExistence(timeout: 4))
        next()
        XCTAssertTrue(app.staticTexts["A quick health check"].waitForExistence(timeout: 4))
        next()
        let agree = app.switches["I agree to Anurja storing my training and health data as described."]
        XCTAssertTrue(agree.waitForExistence(timeout: 4))
        reveal(agree)
        agree.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        next()
        XCTAssertTrue(app.staticTexts["Your starter plan"].waitForExistence(timeout: 4))
        app.buttons["Start training"].tap()

        // Train → free workout → log a set → finish with effort → summary.
        let trainTab = app.tabBars.buttons["Train"]
        XCTAssertTrue(trainTab.waitForExistence(timeout: 8))
        trainTab.tap()
        app.buttons["Start a workout"].tap()
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 4))
        reveal(start)
        start.tap()
        let pick = app.buttons["Log a different exercise"]
        XCTAssertTrue(pick.waitForExistence(timeout: 6))
        pick.tap()
        let squat = app.buttons["Goblet squat"]
        XCTAssertTrue(squat.waitForExistence(timeout: 4))
        squat.tap()
        let logSet = app.buttons["Log set"]
        XCTAssertTrue(logSet.waitForExistence(timeout: 4))
        logSet.tap()
        XCTAssertTrue(app.staticTexts["Logged sets"].waitForExistence(timeout: 4))
        app.buttons["Finish"].tap()
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        save.tap()
        XCTAssertTrue(app.staticTexts["Nice work!"].waitForExistence(timeout: 6))
        app.buttons["Done"].tap()

        // Nutrition → log water.
        app.tabBars.buttons["Nutrition"].tap()
        let water = app.buttons["+250 ml"]
        XCTAssertTrue(water.waitForExistence(timeout: 4))
        water.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "250 of")).firstMatch.waitForExistence(timeout: 4))

        // More → Privacy → delete all data returns to onboarding.
        app.tabBars.buttons["More"].tap()
        app.buttons["Privacy and your data"].tap()
        let delete = app.buttons["Delete all my data"]
        XCTAssertTrue(delete.waitForExistence(timeout: 4))
        delete.tap()
        let confirm = app.buttons["Delete everything"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 4))
        confirm.tap()
        XCTAssertTrue(app.buttons["Begin your journey"].waitForExistence(timeout: 6))
    }

    func testHindiLaunch() {
        app.terminate()
        app.launchArguments = ["-AnurjaInMemoryStore", "-AppleLanguages", "(hi)", "-AppleLocale", "hi_IN"]
        app.launch()
        XCTAssertTrue(app.buttons["अपनी यात्रा शुरू करें"].waitForExistence(timeout: 5))
    }

    func testTamilLaunch() {
        app.terminate()
        app.launchArguments = ["-AnurjaInMemoryStore", "-AppleLanguages", "(ta)", "-AppleLocale", "ta_IN"]
        app.launch()
        XCTAssertTrue(app.buttons["உங்கள் பயணத்தைத் தொடங்குங்கள்"].waitForExistence(timeout: 5))
    }

    private func next() {
        let button = app.buttons["Next"]
        XCTAssertTrue(button.waitForExistence(timeout: 4))
        button.tap()
    }

    private func reveal(_ element: XCUIElement) {
        var attempts = 0
        while !element.isHittable && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }
    }
}
