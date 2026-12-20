import XCTest

final class FlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        executionTimeAllowance = 900
    }

    private func launch(_ args: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + args
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func testEmptyFirstOpen() {
        launch()
        XCTAssertTrue(app.otherElements["home.empty"].waitForExistence(timeout: 10) || app.staticTexts["Log your first donation"].waitForExistence(timeout: 5))
        shot("store-en-05-empty")
    }

    func testHomeWithSample() {
        launch(["-sample"])
        XCTAssertTrue(app.staticTexts.matching(identifier: "home.monthTotal").firstMatch.waitForExistence(timeout: 10))
        shot("store-en-01-home")
    }

    func testLogDonationFlow() {
        launch(["-sample"])
        let log = app.buttons["home.log"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        log.tap()
        let save = app.buttons["log.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        shot("store-en-02-log")
        save.tap()
        XCTAssertTrue(app.buttons["home.log"].waitForExistence(timeout: 10))
    }

    func testReviewDemo() {
        func pause(_ s: Double = 2) { Thread.sleep(forTimeInterval: s) }
        launch(["-sample"]); pause(3)
        XCTAssertTrue(app.buttons["home.log"].waitForExistence(timeout: 10))
        app.buttons["home.log"].tap(); pause(3)
        XCTAssertTrue(app.buttons["log.save"].waitForExistence(timeout: 10))
        app.buttons["log.save"].tap(); pause(3)
        if app.buttons["milestone.done"].waitForExistence(timeout: 3) { app.buttons["milestone.done"].tap(); pause() }
        app.tabBars.buttons["History"].tap(); pause(3)
        app.tabBars.buttons["Trends"].tap(); pause(3)
        app.tabBars.buttons["Settings"].tap(); pause(2)
        XCTAssertTrue(app.buttons["settings.pro"].waitForExistence(timeout: 10))
        app.buttons["settings.pro"].tap(); pause(3)
        XCTAssertTrue(app.buttons["paywall.buy"].waitForExistence(timeout: 10))
        app.buttons["paywall.close"].tap(); pause(2)
        app.tabBars.buttons["Home"].tap(); pause(3)
    }

    func testTabsAndPaywall() {
        launch(["-sample"])
        app.tabBars.buttons["Trends"].tap()
        shot("store-en-03-trends")
        app.tabBars.buttons["History"].tap()
        shot("store-en-04-history")
        app.tabBars.buttons["Settings"].tap()
        let pro = app.buttons["settings.pro"]
        XCTAssertTrue(pro.waitForExistence(timeout: 10))
        pro.tap()
        XCTAssertTrue(app.buttons["paywall.buy"].waitForExistence(timeout: 10))
        shot("paid-01-paywall")
        app.buttons["paywall.close"].tap()
    }
}
