import XCTest

/// Launches the real app in the iOS Simulator. Never grants or requests location or
/// notification permission: the first-launch sheet is dismissed with "ليس الآن" or skipped.
/// Screenshots are real simulator captures attached to the result bundle (CI exports them).
final class WaqarUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// `showLocationChoice` overrides the app's `waqar.didShowLocationChoice` flag through
    /// the launch-argument defaults domain, so each test starts in a known state.
    private func launch(showLocationChoice: Bool = false, extraArguments: [String] = []) {
        app.launchArguments = ["-waqar.didShowLocationChoice", showLocationChoice ? "NO" : "YES"] + extraArguments
        app.launch()
    }

    private func text(_ label: String) -> XCUIElement { app.staticTexts[label] }

    /// SwiftUI wraps interpolated values in Unicode bidi-isolation marks (U+2066–U+2069);
    /// strip them before comparing visible labels.
    private func plain(_ label: String) -> String {
        String(String.UnicodeScalarView(label.unicodeScalars.filter { !(0x2066...0x2069).contains($0.value) }))
    }

    private func openTab(_ title: String) {
        let button = app.tabBars.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "tab \(title)")
        button.tap()
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Swipes up until `element` is hittable (content lives in scroll views).
    private func reveal(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing \(element)", file: file, line: line)
        var attempts = 0
        while !element.isHittable && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(element.isHittable, "not reachable: \(element)", file: file, line: line)
    }

    func testHomeOpensFirstWithTheFiveApprovedTabs() {
        launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 30))
        for title in ["الرئيسية", "القرآن", "الأذكار", "الصلاة", "المزيد"] {
            XCTAssertTrue(tabBar.buttons[title].exists, "missing tab \(title)")
        }
        XCTAssertTrue(text("الصلاة القادمة").exists, "Home is the first screen")
        XCTAssertTrue(text("الشروق").exists, "day strip includes sunrise")
        snapshot("01-home")
    }

    func testFirstLaunchLocationChoiceIsDismissibleWithoutPermissionPrompt() {
        launch(showLocationChoice: true)
        let notNow = app.buttons["ليس الآن"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 30))
        XCTAssertTrue(text("مواقيت الصلاة في مدينتك").exists)
        XCTAssertTrue(app.buttons["السماح أثناء الاستخدام"].exists)
        XCTAssertTrue(app.buttons["السماح دائمًا"].exists)
        snapshot("00-location-choice")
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
        XCTAssertTrue(text("المصحف برواية حفص").exists, "official-source card is shown")
        XCTAssertTrue(text("تقدم الختمة").exists)
        snapshot("02-quran")

        openTab("الأذكار")
        XCTAssertTrue(text("الأذكار والأدعية").waitForExistence(timeout: 10))
        XCTAssertTrue(text("مراجعة حصن المسلم").exists)
        let gate = app.descendants(matching: .any)["adhkar.gate"]
        for category in ["أذكار الصباح", "أذكار المساء", "أذكار بعد الصلاة",
                         "أذكار النوم والاستيقاظ", "أذكار المسجد", "أدعية متنوعة"] {
            let chip = app.buttons[category]
            XCTAssertTrue(chip.waitForExistence(timeout: 5), "chip \(category)")
            chip.tap()
            XCTAssertTrue(chip.wait(for: \.isSelected, toEqual: true, timeout: 5), "\(category) selected")
            let shown = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", category, "بانتظار الاعتماد"),
                object: gate)
            XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: 5), .completed, "\(category) stays pending approval")
        }
        app.buttons["أذكار الصباح"].tap()
        snapshot("03-adhkar")

        openTab("الصلاة")
        XCTAssertTrue(text("مواقيت اليوم").waitForExistence(timeout: 10))
        XCTAssertGreaterThan(app.staticTexts.matching(NSPredicate(format: "label == %@", "غير متاح حتى تحديد الموقع")).count, 0,
                             "no prayer times are invented without a location")
        snapshot("04-prayer")

        openTab("المزيد")
        XCTAssertTrue(text("الإشعارات").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["طلب إذن الإشعارات"].exists)
        XCTAssertGreaterThanOrEqual(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "قريبًا")).count, 1,
                                    "unbuilt features are marked as coming later")
        snapshot("05-more")

        openTab("الرئيسية")
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10))
    }

    func testHomeShortcutsAndSettingsButtonNavigate() {
        launch()
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        let qibla = app.buttons["القبلة"]
        reveal(qibla)
        qibla.tap()
        XCTAssertTrue(text("مواقيت اليوم").waitForExistence(timeout: 10), "qibla shortcut opens the Prayer section")
        openTab("الرئيسية")
        let settings = app.buttons["الإعدادات والمزيد"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(text("الإشعارات").waitForExistence(timeout: 10))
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

    /// Records a prayer through the real UI, relaunches, and checks it survived; then undoes it.
    func testPerformedPrayerPersistsAcrossRelaunch() {
        launch()
        openTab("الصلاة")
        let fajr = app.buttons["أُدّيت صلاة الفجر"]
        reveal(fajr)
        if fajr.isSelected { fajr.tap() }   // normalize leftover state from an earlier run
        XCTAssertTrue(fajr.wait(for: \.isSelected, toEqual: false, timeout: 5))
        fajr.tap()
        XCTAssertTrue(fajr.wait(for: \.isSelected, toEqual: true, timeout: 5))
        XCTAssertTrue(plain(app.staticTexts["prayer.performedSummary"].label).contains("١"), "summary uses Arabic-Indic digits")

        app.terminate()
        launch()
        openTab("الصلاة")
        let restored = app.buttons["أُدّيت صلاة الفجر"]
        reveal(restored)
        XCTAssertTrue(restored.isSelected, "performed state survived relaunch")
        restored.tap()
        XCTAssertTrue(restored.wait(for: \.isSelected, toEqual: false, timeout: 5), "correction (undo) works")
    }

    /// Confirms a khatma page through the real UI, relaunches, verifies it, then undoes it.
    func testKhatmaConfirmationPersistsAndCanBeUndone() {
        launch()
        openTab("القرآن")
        let summary = app.staticTexts["khatma.summary"]
        let undo = app.buttons["التراجع عن تأكيد الصفحة"]
        let confirm = app.buttons["تأكيد إتمام قراءة الصفحة"]
        XCTAssertTrue(summary.waitForExistence(timeout: 10))
        if undo.exists {   // normalize leftover state from an earlier run
            reveal(undo); undo.tap()
            app.buttons["نعم، تراجع عن التأكيد"].tap()
        }
        reveal(confirm)
        XCTAssertTrue(plain(summary.label).hasPrefix("٠ "), "starts at zero: \(plain(summary.label))")
        XCTAssertTrue(plain(summary.label).contains("٦٠٤"), "Arabic-Indic digits")
        confirm.tap()
        let yes = app.buttons["نعم، أتممت قراءتها"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        yes.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertTrue(plain(summary.label).hasPrefix("١ "), "one confirmed page: \(plain(summary.label))")
        snapshot("06-quran-khatma-confirmed")

        app.terminate()
        launch()
        openTab("القرآن")
        XCTAssertTrue(summary.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(summary.label).hasPrefix("١ "), "confirmation survived relaunch: \(plain(summary.label))")
        reveal(undo)
        undo.tap()
        let yesUndo = app.buttons["نعم، تراجع عن التأكيد"]
        XCTAssertTrue(yesUndo.waitForExistence(timeout: 5))
        yesUndo.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(plain(summary.label).hasPrefix("٠ "), "undo removed it: \(plain(summary.label))")
    }

    /// Accessibility text size: essential navigation and actions stay reachable.
    func testLargestAccessibilityTextKeepsEssentialControlsReachable() {
        launch(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        snapshot("07-home-accessibility-xxxl")
        for title in ["الرئيسية", "القرآن", "الأذكار", "الصلاة", "المزيد"] {
            let tab = app.tabBars.buttons[title]
            XCTAssertTrue(tab.exists && tab.isHittable, "tab \(title) reachable")
        }
        openTab("القرآن")
        XCTAssertTrue(app.staticTexts["khatma.summary"].waitForExistence(timeout: 10))
        let confirm = app.buttons["تأكيد إتمام قراءة الصفحة"]
        reveal(confirm.exists ? confirm : app.buttons["التراجع عن تأكيد الصفحة"])
        snapshot("08-quran-accessibility-xxxl")
        openTab("الصلاة")
        reveal(app.buttons["أُدّيت صلاة العشاء"])
        snapshot("09-prayer-accessibility-xxxl")
    }

    // MARK: - Phase 05: official Quran reader, reciters, safe area

    private func back() {
        // The system back button: any navigation-bar button that is not the reader's own toolbar item.
        let button = app.navigationBars.buttons.matching(NSPredicate(format: "identifier != %@", "reader.bookmarkPage")).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    private func pageLabel() -> String { plain(app.staticTexts["reader.pageLabel"].label) }

    /// The page label's digits sit inside bidi isolation marks, so an NSPredicate on the raw label
    /// never matches; poll the stripped label instead.
    private func waitForPage(_ digits: String, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if app.staticTexts["reader.pageLabel"].exists, pageLabel().hasPrefix("الصفحة \(digits) ") { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return false
    }

    /// Opens a surah from the index, pages forward, and checks the saved position survives relaunch.
    func testQuranReaderNavigatesAndRestoresPositionAfterRelaunch() {
        launch()
        openTab("القرآن")
        let index = app.buttons["quran.index"]
        reveal(index)
        index.tap()
        XCTAssertTrue(app.buttons["surah.2"].waitForExistence(timeout: 10))
        snapshot("10-quran-index")
        app.buttons["surah.2"].tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
        XCTAssertTrue(pageLabel().hasPrefix("الصفحة ٢ "), "al-Baqarah starts on page 2: \(pageLabel())")
        snapshot("11-quran-reader-page-2")
        let next = app.buttons["reader.next"]
        reveal(next)
        next.tap()
        XCTAssertTrue(waitForPage("٣"), "next page shown: \(pageLabel())")
        back(); back()
        let resume = app.staticTexts["quran.resumeLine"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(resume.label).contains("الصفحة ٣"), "position saved: \(plain(resume.label))")

        app.terminate()
        launch()
        openTab("القرآن")
        XCTAssertTrue(app.staticTexts["quran.resumeLine"].waitForExistence(timeout: 10))
        XCTAssertTrue(plain(app.staticTexts["quran.resumeLine"].label).contains("الصفحة ٣"), "restored after relaunch")
        app.buttons["quran.resume"].tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
        XCTAssertTrue(pageLabel().hasPrefix("الصفحة ٣ "), "resume opens the saved page: \(pageLabel())")
    }

    /// Adds a bookmark from the reader, sees it on the Quran tab, deletes it.
    func testBookmarkCanBeAddedAndDeleted() {
        launch()
        openTab("القرآن")
        // Normalize: remove bookmarks left by an earlier run.
        while app.buttons["bookmark.delete"].firstMatch.exists {
            reveal(app.buttons["bookmark.delete"].firstMatch)
            app.buttons["bookmark.delete"].firstMatch.tap()
            app.buttons["حذف"].tap()
        }
        reveal(app.buttons["quran.index"])
        app.buttons["quran.index"].tap()
        XCTAssertTrue(app.buttons["surah.1"].waitForExistence(timeout: 10))
        app.buttons["surah.1"].tap()
        let add = app.buttons["reader.bookmarkPage"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        back(); back()
        let open = app.buttons["bookmark.open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), "bookmark listed on the Quran tab")
        snapshot("12-quran-bookmark")
        let delete = app.buttons["bookmark.delete"].firstMatch
        reveal(delete)
        delete.tap()
        app.buttons["حذف"].tap()
        XCTAssertFalse(app.buttons["bookmark.open"].firstMatch.waitForExistence(timeout: 3), "bookmark deleted")
    }

    /// Offline search over the official text opens the matching page.
    func testOfflineSearchFindsTheOfficialVerse() {
        launch()
        openTab("القرآن")
        reveal(app.buttons["quran.search"])
        app.buttons["quran.search"].tap()
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("الحمد لله رب العالمين")
        let result = app.buttons["search.result"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10), "official verse found offline")
        snapshot("13-quran-search")
        result.tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
    }

    /// The five approved reciters stay listed in order; nothing is playable without a written grant.
    func testRecitersListFiveApprovedNamesAndNoPlayableAudio() {
        launch()
        openTab("القرآن")
        let link = app.buttons["quran.recitations"]
        reveal(link)
        link.tap()
        for key in ["yasser_aldossary", "omar_bin_diya", "hazza_albalushi", "maher_almuaiqly", "abdullah_albuayjan"] {
            XCTAssertTrue(app.buttons["reciter.\(key)"].waitForExistence(timeout: 10), "reciter \(key) listed")
        }
        XCTAssertTrue(plain(app.buttons["reciter.omar_bin_diya"].label).contains("غير متوفر في المصدر"))
        app.buttons["reciter.yasser_aldossary"].tap()
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "تشغيل")).firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertFalse(play.isEnabled, "playback disabled until written permission")
        snapshot("14-reciters")
    }

    /// The last content of every tab scrolls fully above the tab bar (safe area), and an interactive
    /// control near the bottom stays reachable.
    func testBottomContentScrollsClearOfTheTabBar() {
        launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 30))
        let cases: [(tab: String, last: XCUIElement, control: XCUIElement)] = [
            ("الرئيسية", app.staticTexts["آية اليوم"], app.buttons["home.adhkarCard"]),
            ("القرآن", app.buttons["quran.recitations"], app.buttons["quran.recitations"]),
            ("الأذكار", app.staticTexts["مراجعة حصن المسلم"], app.buttons["أذكار الصباح"]),
            ("الصلاة", app.staticTexts["القبلة"], app.buttons["أُدّيت صلاة العشاء"]),
            ("المزيد", app.staticTexts["more.version"], app.buttons["more.sources"]),
        ]
        for item in cases {
            openTab(item.tab)
            XCTAssertTrue(item.control.waitForExistence(timeout: 10), "\(item.tab) control exists")
            reveal(item.control)
            for _ in 0..<6 { app.swipeUp() }
            XCTAssertTrue(item.last.waitForExistence(timeout: 5), "\(item.tab) last content exists")
            XCTAssertLessThanOrEqual(item.last.frame.maxY, tabBar.frame.minY + 1,
                                     "\(item.tab): last content ends above the tab bar")
            XCTAssertTrue(item.last.isHittable, "\(item.tab): last content visible")
        }
    }
}
