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
        onboard()

        // Train → free workout → log a set → finish with effort → summary.
        openTab("Train")
        // A training day offers today's session first; any day offers a free workout.
        let different = app.buttons["Start a Different Workout"]
        (different.waitForExistence(timeout: 4) ? different : app.buttons["Start a Workout"]).tap()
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
        openTab("Nutrition")
        let water = app.buttons["Add 250 millilitres"]
        XCTAssertTrue(water.waitForExistence(timeout: 4))
        reveal(water)
        water.tap()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "250 of")).firstMatch
                .waitForExistence(timeout: 4))

        // Profile → Privacy → delete all data returns to onboarding.
        openProfile()
        app.buttons["Privacy and Your Data"].tap()
        let delete = app.buttons["Delete all my data"]
        XCTAssertTrue(delete.waitForExistence(timeout: 4))
        delete.tap()
        let confirm = app.buttons["Delete everything"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 4))
        confirm.tap()
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 6))
    }

    func testCameraSetup() {
        onboard()
        openTab("Train")
        choose("Count reps with your camera")
        // The simulator has no camera, so the app must say so and keep manual logging.
        XCTAssertTrue(
            app.staticTexts["Camera rep counting is not available on this device. You can still log every set by hand."]
                .waitForExistence(timeout: 4))
        let squat = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Bodyweight squat")).firstMatch
        XCTAssertTrue(squat.waitForExistence(timeout: 4))
        squat.tap()
        XCTAssertTrue(app.staticTexts["Where to put your phone"].waitForExistence(timeout: 4))
        let framing = app.staticTexts["Step 5. Your whole body, head to feet, must be in the frame. Good light helps."]
        reveal(framing)
        XCTAssertTrue(framing.exists)
        XCTAssertTrue(app.buttons["Start counting"].exists)
        // The setup screen's own back button (on iPad the sidebar has a bar of its own).
        app.navigationBars["Bodyweight squat"].buttons.element(boundBy: 0).tap()
        let privacy = app.buttons["Camera and video"]
        reveal(privacy)
        privacy.tap()
        XCTAssertTrue(app.navigationBars["Camera and video"].waitForExistence(timeout: 4))
    }

    func testCoachSharing() {
        onboard()
        openProfile()
        app.buttons["Sharing With Your Coach"].tap()
        // Sharing starts only after Sign in with Apple, which a UI test cannot complete.
        XCTAssertTrue(app.navigationBars["Sharing"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Sign in with Apple"].waitForExistence(timeout: 4))
        XCTAssertTrue(
            app.staticTexts[
                """
                Your data goes to your own private iCloud, only after you turn syncing on. Anurja's team cannot \
                read it.
                """
            ].exists)
        XCTAssertFalse(app.buttons["Invite a coach or trainer"].exists)
    }

    func testHindiLaunch() {
        app.terminate()
        app.launchArguments = ["-AnurjaInMemoryStore", "-AppleLanguages", "(hi)", "-AppleLocale", "hi_IN"]
        app.launch()
        XCTAssertTrue(app.buttons["शुरू करें"].waitForExistence(timeout: 5))
    }

    func testTamilLaunch() {
        app.terminate()
        app.launchArguments = ["-AnurjaInMemoryStore", "-AppleLanguages", "(ta)", "-AppleLocale", "ta_IN"]
        app.launch()
        XCTAssertTrue(app.buttons["தொடங்குங்கள்"].waitForExistence(timeout: 5))
    }

    /// Onboarding: Everyday Fitness, goal, about you, schedule, health check, privacy, plan.
    private func onboard() {
        let begin = app.buttons["Get Started"]
        XCTAssertTrue(begin.waitForExistence(timeout: 8))
        begin.tap()
        XCTAssertTrue(app.staticTexts["How will you use Anurja?"].waitForExistence(timeout: 4))
        // Continue stays disabled until a choice is made.
        XCTAssertFalse(app.buttons["Continue"].isEnabled)
        choose("Everyday Fitness")
        next()
        choose("Get stronger")
        next()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        name.typeText("Asha\n")
        next()
        XCTAssertTrue(app.staticTexts["Experience and schedule"].waitForExistence(timeout: 4))
        next()
        XCTAssertTrue(app.staticTexts["Quick health check"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Continue"].isEnabled)
        choose("None of these apply to me")
        next()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 4))
        reveal(skip)
        skip.tap()
        XCTAssertTrue(app.staticTexts["Your plan is ready"].waitForExistence(timeout: 4))
        let start = app.buttons["Start Training"]
        reveal(start)
        start.tap()
    }

    /// iPhone opens Profile from the avatar on Today; iPad also lists it in the sidebar.
    private func openProfile() {
        if app.tabBars.buttons["Today"].waitForExistence(timeout: 4) {
            app.tabBars.buttons["Today"].tap()
            app.buttons["Profile"].tap()
        } else {
            openTab("Profile")
        }
    }

    /// iPhone shows a tab bar; iPad shows the same tabs as a sidebar.
    private func openTab(_ name: String) {
        let tab = app.tabBars.buttons[name]
        let sidebarItem = app.staticTexts.matching(NSPredicate(format: "label == %@", name)).element(boundBy: 0)
        XCTAssertTrue(tab.waitForExistence(timeout: 8) || sidebarItem.exists, "No \(name) tab")
        (tab.exists ? tab : sidebarItem).tap()
    }

    /// Choice and navigation rows read their title and detail together, so match on the title.
    private func choose(_ title: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4), "No \(title) choice")
        reveal(row)
        row.tap()
    }

    private func next() {
        // Continue enables a moment after a choice, and tapping it while disabled does nothing.
        let button = app.buttons["Continue"]
        let enabled = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: button)
        wait(for: [enabled], timeout: 4)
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
