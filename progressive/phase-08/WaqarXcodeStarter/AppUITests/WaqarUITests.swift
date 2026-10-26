import XCTest

/// Launches the real app in the iOS Simulator. Never grants or requests location or
/// notification permission: the first-launch sheet is dismissed with "ليس الآن".
final class WaqarUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// `showLocationChoice` overrides the app's `waqar.didShowLocationChoice` flag through
    /// the launch-argument defaults domain, so each test starts in a known state.
    private func launch(showLocationChoice: Bool = false) {
        app.launchArguments += ["-waqar.didShowLocationChoice", showLocationChoice ? "NO" : "YES"]
        app.launch()
    }

    private func text(_ label: String) -> XCUIElement { app.staticTexts[label] }

    private func openTab(_ title: String) {
        let button = app.tabBars.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "tab \(title)")
        button.tap()
    }

    func testHomeOpensFirstWithTheFiveApprovedTabs() {
        launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 30))
        for title in ["الرئيسية", "القرآن", "الأذكار", "الصلاة", "المزيد"] {
            XCTAssertTrue(tabBar.buttons[title].exists, "missing tab \(title)")
        }
        XCTAssertTrue(text("الصلاة القادمة").exists, "Home is the first screen")
    }

    func testFirstLaunchLocationChoiceIsDismissibleWithoutPermissionPrompt() {
        launch(showLocationChoice: true)
        let notNow = app.buttons["ليس الآن"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 30))
        XCTAssertTrue(text("مواقيت الصلاة في مدينتك").exists)
        XCTAssertTrue(app.buttons["السماح أثناء الاستخدام"].exists)
        XCTAssertTrue(app.buttons["السماح دائمًا"].exists)
        notNow.tap()
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10))
        XCTAssertFalse(notNow.exists)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.firstMatch.waitForExistence(timeout: 2), "no system permission prompt")
    }

    func testEachTabShowsItsScreenAndHonestContentGates() {
        launch()
        openTab("القرآن")
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10))
        XCTAssertTrue(text("المصحف برواية حفص").exists, "Quran stays gated until the official text is imported")
        XCTAssertTrue(text("تقدم الختمة").exists)

        openTab("الأذكار")
        XCTAssertTrue(text("الأذكار والأدعية").waitForExistence(timeout: 10))
        XCTAssertTrue(text("مراجعة حصن المسلم").exists)
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "بانتظار الاعتماد")).count, 6,
                       "all six adhkar categories stay pending approval")

        openTab("الصلاة")
        XCTAssertTrue(text("مواقيت اليوم").waitForExistence(timeout: 10))
        XCTAssertGreaterThan(app.staticTexts.matching(NSPredicate(format: "label == %@", "غير متاح حتى تحديد الموقع")).count, 0,
                             "no prayer times are invented without a location")

        openTab("المزيد")
        XCTAssertTrue(text("الإشعارات").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["طلب إذن الإشعارات"].exists)

        openTab("الرئيسية")
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10))
    }

    func testWidgetDeepLinksOpenTheirTabs() {
        launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
        app.open(URL(string: "waqar://quran")!)
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10))
        app.open(URL(string: "waqar://qibla")!)
        XCTAssertTrue(text("مواقيت اليوم").waitForExistence(timeout: 10))
        app.open(URL(string: "waqar://adhkar")!)
        XCTAssertTrue(text("الأذكار والأدعية").waitForExistence(timeout: 10))
    }
}
