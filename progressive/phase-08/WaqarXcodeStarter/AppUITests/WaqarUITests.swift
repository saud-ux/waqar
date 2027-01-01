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
    /// `resetPrayerSettings` clears the saved city, calculation, iqama and reminder choices
    /// (WaqarSession honours it only when passed as a launch argument); relaunch checks pass false.
    /// The simulator is in English, so the language is given too (D215); nil leaves it unchosen.
    private func launch(showLocationChoice: Bool = false, resetPrayerSettings: Bool = true, language: String? = "ar",
                        extraArguments: [String] = []) {
        let languageArguments: [String] = language.map { ["-waqar.language", $0, "-AppleLanguages", "(\($0))"] } ?? []
        app.launchArguments = ["-waqar.didShowLocationChoice", showLocationChoice ? "NO" : "YES",
                               "-waqar.uitest.resetPrayerSettings", resetPrayerSettings ? "YES" : "NO"]
            + languageArguments + extraArguments
        app.launch()
    }

    private func text(_ label: String) -> XCUIElement { app.staticTexts[label] }

    /// SwiftUI wraps interpolated values in Unicode bidi-isolation marks (U+2066–U+2069);
    /// strip them before comparing visible labels.
    private func plain(_ label: String) -> String {
        String(String.UnicodeScalarView(label.unicodeScalars.filter { !(0x2066...0x2069).contains($0.value) }))
    }

    /// Taps a tab. The Quran tab opens on the mushaf (D21); `quranHub` (default) then opens its menu
    /// («قائمة المصحف»), where the index, search, bookmarks and khatma live.
    private func openTab(_ title: String, quranHub: Bool = true) {
        // D23: the prayer screen is no longer a tab; it opens from «المزيد» → «مواقيت الصلاة».
        if title == "الصلاة" {
            openTab("المزيد")
            let times = app.buttons["more.prayerTimes"]
            reveal(times)
            times.tap()
            return
        }
        // D122: Home uses the native tab bar too, so every tab is reached the same way.
        do {
            let button = app.tabBars.buttons[title]
            // D78: on iOS 26.1+ the tab bar shrinks to the selected tab after a scroll down. As a
            // user would, tap the shrunken bar (or scroll back up) so it expands, then choose.
            if !button.waitForExistence(timeout: 2) {
                let shrunken = app.tabBars.buttons.firstMatch
                if shrunken.exists { shrunken.tap() }
                if !button.waitForExistence(timeout: 2) {
                    app.swipeDown()
                    _ = button.waitForExistence(timeout: 2)
                }
            }
            XCTAssertTrue(button.waitForExistence(timeout: 10), "tab \(title)")
            button.tap()
            // Right after launch the first tap can land while the app is still settling: tap again until chosen.
            for _ in 0..<3 where button.exists && !button.isSelected {
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                if !button.isSelected { button.tap() }
            }
        }
        // Back to Home's first screen if the prayer screen was left open there.
        if title == "الرئيسية", !app.descendants(matching: .any)["home.city"].waitForExistence(timeout: 2) {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
        }
        // Back to «المزيد»'s first screen if a screen pushed there (the prayer times, opened by
        // `openTab("الصلاة")`) is still open: re-tapping the selected tab does not reliably pop to
        // the root in SwiftUI, which made testBottomContentScrollsClearOfTheTabBar flaky.
        if title == "المزيد" {
            for _ in 0..<3 where !app.buttons["more.sources"].waitForExistence(timeout: 2) {
                let back = app.navigationBars.buttons.element(boundBy: 0)
                guard back.exists else { break }
                back.tap()
            }
        }
        if title == "القرآن", quranHub {
            // The tab opens on the mushaf, whose bar may already have gone by itself (D212).
            if app.buttons["reader.hub"].waitForExistence(timeout: 5) || app.staticTexts["reader.pageLabel"].exists {
                leaveReader("reader.hub")
            }
        }
    }

    /// The approved Home has its own compact floating navigation bar; other tabs are native.
    private func navigationIsReady(timeout: TimeInterval = 30) -> Bool {
        app.tabBars.firstMatch.waitForExistence(timeout: timeout)
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Scrolls to the target even if SwiftUI has not instantiated its lazy grid row.
    /// At Accessibility XXXL text size, Quran's search action is below the viewport:
    /// waitForExistence(10) BEFORE scrolling incorrectly fails an otherwise reachable
    /// control. Keep failing when a real action is absent or not interactable.
    private func reveal(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        if !element.waitForExistence(timeout: 2) {
            // LazyVGrid only materializes rows near the viewport; scrolling must
            // happen before XCTest can query an offscreen row's accessibility ID.
            for _ in 0..<10 where !element.exists {
                app.swipeUp()
            }
        }
        var attempts = 0
        while element.exists && !element.isHittable && attempts < 10 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(element.exists, "missing after scrolling: \(element)", file: file, line: line)
        XCTAssertTrue(element.isHittable, "not reachable after scrolling: \(element)", file: file, line: line)
    }

    /// Quick integration smoke: Home shows the same native tab bar as every other tab (D122).
    func testHomeNativeTabSwitchesToOtherTabs() {
        launch()
        let quranButton = app.tabBars.buttons["القرآن"]
        XCTAssertTrue(quranButton.waitForExistence(timeout: 10), "native Quran tab on Home")
        quranButton.tap()
        // The Quran tab opens on the mushaf (D21), which now keeps the native tab bar (D123). Its top bar can fade by
        // itself between two looks, so the mushaf is known by its page line, which stays.
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10), "the Quran tab opens on the mushaf")
        let adhkarTab = app.tabBars.buttons["الأذكار"]
        XCTAssertTrue(adhkarTab.waitForExistence(timeout: 10) && adhkarTab.isHittable,
                      "the mushaf shows the native tab bar (D123)")
        adhkarTab.tap()
        XCTAssertTrue(app.staticTexts["adhkar.title"].waitForExistence(timeout: 10),
                      "native tab switches to adhkar")
        XCTAssertTrue(app.tabBars.buttons["المزيد"].exists, "native tab bar persists")
    }

    func testHomeOpensFirstWithTheFiveApprovedTabs() {
        launch()
        XCTAssertTrue(navigationIsReady(), "approved Home navigation")
        for title in ["الرئيسية", "القرآن", "الأذكار", "القبلة", "المزيد"] {
            XCTAssertTrue(app.tabBars.buttons[title].exists, "missing Home tab \(title)")
        }
        XCTAssertTrue(text("الصلاة القادمة").exists, "Home is the first screen")
        XCTAssertTrue(app.buttons["home.time.sunrise"].exists, "day strip includes sunrise")
        snapshot("01-home")
    }

    func testFirstLaunchLocationChoiceIsDismissibleWithoutPermissionPrompt() {
        launch(showLocationChoice: true)
        let notNow = app.buttons["ليس الآن"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 30))
        XCTAssertTrue(text("قبل أن تبدأ").exists)
        XCTAssertTrue(app.buttons["welcome.permissions"].exists, "«متابعة» brings the phone's questions (D276)")
        XCTAssertTrue(app.buttons["اختيار المدينة يدويًا"].exists, "manual city is always offered (D10)")
        snapshot("00-location-choice")
        notNow.tap()
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10))
        XCTAssertFalse(notNow.exists)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.firstMatch.waitForExistence(timeout: 2), "no system permission prompt")
    }

    /// D215: a new user picks the language first, then the location is asked in it.
    func testANewUserChoosesTheLanguageFirst() {
        launch(showLocationChoice: true, language: nil)
        let english = app.buttons["welcome.language.en"]
        XCTAssertTrue(english.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["welcome.language.ar"].exists)
        snapshot("00-language-welcome")
        english.tap()
        let notNow = app.buttons["Not now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 15), "the location is asked in the chosen language")
        notNow.tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 10))
        snapshot("00-home-english")
    }

    /// D215: who used the app before stays in Arabic on an English phone, until «المزيد» changes it.
    func testTheLanguageCardChangesTheWholeAppAndBack() {
        launch(language: nil)
        openTab("المزيد")
        let english = app.buttons["English"]
        reveal(english)
        english.tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 10))
        snapshot("00-more-english")
        let arabic = app.buttons["العربية"]
        reveal(arabic)
        arabic.tap()
        XCTAssertTrue(app.tabBars.buttons["الرئيسية"].waitForExistence(timeout: 10))
    }

    /// D282: every language of the app is in the list, and one that is written from the left takes the whole app.
    func testTheLanguageListHasEveryLanguageAndTurkishOpens() {
        launch(language: nil)
        openTab("المزيد")
        let others = app.buttons["more.language.others"]
        reveal(others)
        others.tap()
        XCTAssertTrue(app.buttons["language.ar"].waitForExistence(timeout: 10))
        snapshot("00-language-list")
        for code in ["en", "ur", "id", "tr", "fr", "bn", "hi", "fa", "ru", "es", "de"] {
            XCTAssertTrue(app.buttons["language." + code].exists, code)
        }
        let turkish = app.buttons["language.tr"]
        reveal(turkish)
        turkish.tap()
        XCTAssertTrue(app.tabBars.buttons["Ana sayfa"].waitForExistence(timeout: 10))
        snapshot("00-more-turkish")
    }

    /// D282: «التفسير» among a verse's tools opens al-Muyassar beside the verse, without the network.
    func testAVersesTafsirOpensBesideItAndCloses() {
        launch()
        app.open(URL(string: "waqar://quran/page/50")!)
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 20))
        let verse = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)), tool = app.buttons["reader.verse.tafsir"]
        // A tap while the page still settles is not taken: once more if so.
        for _ in 0..<3 where !tool.exists {
            verse.tap()
            _ = tool.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(tool.exists, "the fifth tool")
        snapshot("11-verse-tools")
        tool.tap()
        let text = app.staticTexts["reader.tafsir.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 15))
        XCTAssertFalse(text.label.isEmpty)
        XCTAssertTrue(app.staticTexts["reader.tafsir.credit"].label.contains("مجمع الملك فهد"))
        XCTAssertFalse(tool.exists, "the tools have gone")
        snapshot("11-verse-tafsir")
        app.buttons["reader.tafsir.arabic_saadi"].tap()
        XCTAssertTrue(app.buttons["reader.tafsir.download"].waitForExistence(timeout: 10), "As-Sa'di is downloaded after a tap")
        snapshot("11-verse-tafsir-download")
        app.buttons["reader.tafsir.arabic_moyassar"].tap()
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        app.staticTexts["reader.pageLabel"].tap()
        XCTAssertTrue(text.waitForNonExistence(timeout: 5), "a tap outside closes it")
    }

    func testEachTabShowsItsScreenAndHonestContentGates() {
        launch()
        openTab("القرآن")
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10))
        // D217 shelf: the header has only the title and the reading/listening switch (the riwaya
        // pill went with the owner's new design); source and rights lines live only in
        // «الحقوق والتراخيص» (D37), so none is shown here.
        XCTAssertTrue(app.buttons["quran.khatmaAction"].waitForExistence(timeout: 10), "khatma on the shelf")
        snapshot("02-quran")

        openTab("الأذكار")
        XCTAssertTrue(app.staticTexts["adhkar.title"].waitForExistence(timeout: 10), "adhkar focus mode (D22)")
        // Hisn al-Muslim approved by the owner (D16): every section shows texts, nothing is gated.
        for category in ["أذكار الصباح", "أذكار المساء", "أذكار بعد الصلاة",
                         "أذكار النوم والاستيقاظ", "أذكار المسجد", "أدعية متنوعة"] {
            chooseAdhkarSection(category)
            if category == "أذكار بعد الصلاة" {
                // The real timetable auto-selects the last entered prayer when available.
                // Without a timetable the manual fallback remains available.
                let auto = app.staticTexts["adhkar.automaticPrayer"]
                let manual = app.descendants(matching: .any)["adhkar.afterPrayerPrompt"]
                XCTAssertTrue(auto.exists || manual.exists,
                              "auto-suggest from timetable or ask for manual selection")
                app.buttons["adhkar.afterPrayer.fajr"].tap()
                XCTAssertTrue(app.buttons["adhkar.counter.AFTER_PRAYER_H66"].waitForExistence(timeout: 5))
            }
            XCTAssertFalse(app.descendants(matching: .any)["adhkar.gate"].exists, "\(category) is released")
        }
        chooseAdhkarSection("أذكار الصباح")
        XCTAssertTrue(text("آية الكرسي").waitForExistence(timeout: 5), "first morning dhikr, Quran from the official text")
        let counter = app.buttons["adhkar.counter.MORNING_H75"]
        XCTAssertTrue(counter.waitForExistence(timeout: 5), "morning counter")
        snapshot("03-adhkar")

        openTab("الصلاة")
        // D71: «مواقيت الصلاة» is today's times with the sunnah rawatib; with no location it invents
        // nothing and offers to set one.
        XCTAssertTrue(app.buttons["times.setLocation"].waitForExistence(timeout: 10),
                      "no prayer times are invented without a location")
        XCTAssertFalse(app.buttons["أُدّيت صلاة الفجر"].exists, "«أُدّيت» was removed (D71)")
        snapshot("04-prayer")

        openTab("المزيد")
        XCTAssertTrue(app.buttons["more.notifications"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["more.hijriCalendar"].exists, "the Hijri day card opens the calendar (D24)")
        XCTAssertTrue(app.buttons["settings.location"].exists, "prayer settings are listed in «المزيد» (D68)")
        XCTAssertFalse(app.buttons["more.mosques"].exists, "nearby mosques was removed (D144)")
        snapshot("05-more")

        openTab("الرئيسية")
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10))
    }

    func testHomeShortcutsAndSettingsButtonNavigate() {
        launch()
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        let qibla = app.buttons["home.qibla"]
        reveal(qibla)
        qibla.tap()
        XCTAssertTrue(app.staticTexts["qibla.status"].waitForExistence(timeout: 10), "Qibla shortcut opens the live compass screen")
        XCTAssertTrue(app.staticTexts["qibla.bearingUnavailable"].exists, "no fake direction without a resolved place")
        snapshot("24-approved-qibla")
        openTab("الرئيسية")
        // The Home menu button was removed on 2026-11-10 (it duplicated the «المزيد» tab).
        XCTAssertFalse(app.buttons["الإعدادات والمزيد"].exists)
        openTab("المزيد")
        XCTAssertTrue(app.buttons["more.notifications"].waitForExistence(timeout: 10))
    }

    /// D31: the appearance choice is offered, and the app runs in dark mode («فحمي دافئ»).
    func testDarkAppearanceRunsTheMainScreens() {
        launch(extraArguments: ["-waqar.appearance", "dark"])
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        snapshot("33-home-dark")
        // D256: the mushaf being read is the charcoal page with light ink.
        openTab("القرآن", quranHub: false)
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10), "the Quran tab opens on the mushaf")
        snapshot("38-quran-reader-dark")
        // The bar can go by itself between finding the button and the tap: this taps its place and tries again.
        leaveReader("reader.hub")
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10))
        snapshot("34-quran-menu-dark")
        openTab("المزيد")
        // D51: the appearance is a segmented choice on the page itself.
        let appearance = app.segmentedControls["more.appearance"]
        reveal(appearance)
        XCTAssertTrue(appearance.waitForExistence(timeout: 10))
        XCTAssertTrue(appearance.buttons["داكن"].isSelected, "the saved choice is shown")
        snapshot("35-more-dark")
    }

    /// D129: «زيتوني» is a fourth appearance choice and the app runs in it.
    func testOliveAppearanceRunsTheMainScreens() {
        launch(extraArguments: ["-waqar.appearance", "olive"])
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        snapshot("36-home-olive")
        // D256: the mushaf being read is the olive page with light ink.
        openTab("القرآن", quranHub: false)
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10), "the Quran tab opens on the mushaf")
        snapshot("39-quran-reader-olive")
        openTab("المزيد")
        let appearance = app.segmentedControls["more.appearance"]
        reveal(appearance)
        XCTAssertTrue(appearance.waitForExistence(timeout: 10))
        XCTAssertTrue(appearance.buttons["زيتوني"].isSelected, "the saved choice is shown")
        snapshot("37-more-olive")
    }

    /// D92: «المزيد ← شاركنا رأيك». The user writes and sends from the page itself; nothing opens.
    /// `-waqar.uitest.feedback` stands in for the server, so no test row reaches the real table.
    func testFeedbackIsWrittenAndSentFromTheMorePage() {
        launch(extraArguments: ["-waqar.uitest.feedback", "sent"])
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let field = app.textViews["more.feedback.field"]
        reveal(field)
        let send = app.buttons["more.feedback.send"]
        XCTAssertFalse(send.isEnabled, "nothing to send yet")
        app.segmentedControls["more.feedback.kind"].buttons["مشكلة"].tap()
        field.tap()
        field.typeText("التنبيه لم يصل")
        XCTAssertTrue(send.isEnabled)
        snapshot("41-more-feedback")
        send.tap()
        XCTAssertTrue(app.staticTexts["more.feedback.sent"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.state, .runningForeground, "sent without leaving the app")
        app.buttons["more.feedback.another"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled, "the sent text was cleared")

        // D183: the sent note is in «ملاحظاتي», with its status.
        let mine = app.buttons["more.myFeedback"]
        reveal(mine)
        XCTAssertTrue(mine.exists, "«ملاحظاتي» appears once a note is sent")
        mine.tap()
        let page = app.descendants(matching: .any)["more.myFeedback.page"]
        XCTAssertTrue(page.waitForExistence(timeout: 5))
        let sentNote = app.descendants(matching: .any).matching(identifier: "more.myFeedback.note").firstMatch
        XCTAssertTrue(sentNote.waitForExistence(timeout: 5))
        XCTAssertTrue(sentNote.label.contains("التنبيه لم يصل"), "the note's own words")
        XCTAssertTrue((sentNote.value as? String ?? "").contains("وصلت"), "a new note reads «وصلت»")
        snapshot("42-more-my-feedback")
    }

    /// D92: a failed send says so and keeps the text for another try.
    func testFeedbackFailureKeepsTheText() {
        launch(extraArguments: ["-waqar.uitest.feedback", "failed"])
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let field = app.textViews["more.feedback.field"]
        reveal(field)
        field.tap()
        field.typeText("اقتراح")
        app.buttons["more.feedback.send"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["more.feedback.error"].waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "اقتراح", "the text is kept")
        XCTAssertTrue(app.buttons["more.feedback.send"].isEnabled, "can try again")
    }

    /// D61, D228: «المزيد ← العمرة» starts with «أعدّ بنفسي»; the large button counts the tawaf rounds,
    /// «تراجع» takes one back, and the position survives a relaunch.
    func testUmrahStepsAndRoundCounter() {
        launch(extraArguments: ["-waqar.uitest.resetUmrah", "YES"])
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let row = app.buttons["more.umrah"]
        reveal(row)
        row.tap()
        let stepLine = element("umrah.stepLine")
        XCTAssertTrue(stepLine.waitForExistence(timeout: 10))
        XCTAssertEqual(plain(stepLine.label), "الخطوة 1 من 5 · الإحرام والنية")
        // D228: «ابدأ العمرة» with «أعدّ بنفسي» keeps D61's counting by tap (no location asked).
        XCTAssertTrue(app.buttons["umrah.start"].exists)
        app.buttons["umrah.mode.2"].tap()
        app.buttons["umrah.start"].tap()
        let big = app.buttons["umrah.tap"]
        XCTAssertTrue(big.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["umrah.undo"].isEnabled, "nothing to take back at the start")
        XCTAssertEqual(plain(stepLine.label), "الخطوة 2 من 5 · الطواف")
        XCTAssertTrue(plain(big.label).contains("الشوط 1 من 7"), big.label)
        big.tap()
        big.tap()
        XCTAssertTrue(plain(big.label).contains("الشوط 3 من 7"), big.label)
        app.buttons["umrah.undo"].tap()
        XCTAssertTrue(plain(big.label).contains("الشوط 2 من 7"), big.label)
        snapshot("40-umrah-tawaf")

        app.terminate()
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        reveal(app.buttons["more.umrah"])
        app.buttons["more.umrah"].tap()
        XCTAssertTrue(big.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(big.label).contains("الشوط 2 من 7"), "the round is saved: \(big.label)")
        // Sa'i names the direction of the round being walked.
        app.buttons["umrah.step.4"].tap()
        XCTAssertTrue(plain(big.label).contains("إلى المروة"), big.label)
        big.tap()
        XCTAssertTrue(plain(big.label).contains("إلى الصفا"), big.label)
        snapshot("41-umrah-sai")
    }

    /// D30: «المزيد ← رمضان» counts down to Ramadan outside the month; with a preview Ramadan day the
    /// Home card and the fasting board appear (Debug launch argument).
    func testRamadanBeforeAndDuringTheMonth() {
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let row = app.buttons["more.ramadan"]
        reveal(row)
        row.tap()
        XCTAssertTrue(app.buttons["ramadan.plan.1"].waitForExistence(timeout: 10), "the khatma plan")
        app.terminate()

        launch(extraArguments: ["-waqar.ramadan.preview", "12"])
        let card = app.buttons["home.ramadan"]
        reveal(card)
        snapshot("31-home-ramadan")
        card.tap()
        XCTAssertTrue(app.buttons["ramadan.tarawih"].waitForExistence(timeout: 10), "today's checklist")
        snapshot("32-ramadan-board")
    }

    /// D24/D25: the calendar leaf on «المزيد» turns days and flips, and opens the Umm al-Qura month.
    func testHijriCalendarOpensFromMore() {
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        // D25: the leaf turns to the next day and back, and its reverse shows «ذكر اليوم».
        let flip = app.buttons["more.leafFlip"]
        reveal(flip)
        flip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["more.dailyDhikr"].waitForExistence(timeout: 5), "dhikr of the day")
        flip.tap()
        app.buttons["اليوم التالي"].tap()
        let back = app.buttons["عودة لليوم"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "turning the leaf offers a way back to today")
        back.tap()
        let card = app.buttons["more.hijriCalendar"]
        reveal(card)
        card.tap()
        XCTAssertTrue(app.staticTexts["calendar.month"].waitForExistence(timeout: 10), "month header")
        let month = app.staticTexts["calendar.month"].label
        app.buttons["الشهر التالي"].tap()
        XCTAssertTrue(app.staticTexts["calendar.month"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.staticTexts["calendar.month"].label, month, "the arrow moves to the next month")
        reveal(app.staticTexts["calendar.upcoming"])
        snapshot("30-hijri-calendar")
        // D72: the manual Hijri correction was removed; dates follow Umm al-Qura only.
        XCTAssertFalse(app.segmentedControls["calendar.offset"].exists)
    }

    /// D101: «المزيد ← بطاقات للمشاركة» shows a story card for each kind, with the share actions.
    /// D120: the logo and the name «وقار» are separate, optional additions under the card's text.
    func testShareCardBrandIsOptionalAndCanBeStacked() {
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let row = app.buttons["more.shareCards"]
        reveal(row)
        row.tap()
        XCTAssertTrue(element("share.preview").waitForExistence(timeout: 10))
        // D224: the logo and the name are in «الخط والشعار».
        app.buttons["share.tools"].tap()
        let logo = app.buttons["share.brand.logo"]
        let name = app.buttons["share.brand.name"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5))
        XCTAssertTrue(name.exists)
        let logoWas = logo.isSelected, nameWas = name.isSelected
        logo.tap()
        XCTAssertNotEqual(logo.isSelected, logoWas, "the logo toggles on its own")
        XCTAssertEqual(name.isSelected, nameWas, "the name is a separate choice")
        if !name.isSelected { name.tap() }
        if !logo.isSelected { logo.tap() }
        XCTAssertTrue(logo.isSelected && name.isSelected, "both can be added together")
        snapshot("55-share-brand-both")
        // Leave the saved choice as it was for the other tests.
        if logo.isSelected != logoWas { logo.tap() }
        if name.isSelected != nameWas { name.tap() }
        XCTAssertEqual(logo.isSelected, logoWas)
        XCTAssertEqual(name.isSelected, nameWas)
        app.buttons["share.tools.done"].tap()
        XCTAssertTrue(app.buttons["share.sheet"].waitForExistence(timeout: 5), "«تم» brings the share buttons back")
    }

    /// D260: «المزيد» → «الويدجت» (with the Lock Screen text size, moved there) → a widget's editor.
    func testWidgetsHubOpensFromMoreAndOpensAnEditor() {
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        XCTAssertFalse(app.segmentedControls["more.lockWidgetTextSize"].exists, "the Lock Screen text size moved to «الويدجت»")
        let row = app.buttons["more.widgets"]
        reveal(row)
        row.tap()
        XCTAssertTrue(element("widgets.hub").waitForExistence(timeout: 10))
        XCTAssertTrue(app.segmentedControls["widgets.lockWidgetTextSize"].waitForExistence(timeout: 5), "«شاشة القفل» comes first")
        XCTAssertTrue(element("widgets.lockPreview").exists)
        snapshot("70-widgets-hub")
        let times = element("widgets.card.times")
        reveal(times)
        times.tap()
        XCTAssertTrue(element("widgets.editor").waitForExistence(timeout: 10))
        XCTAssertTrue(element("widgets.editor.preview").exists)
        XCTAssertTrue(element("widgets.editor.look.waqar").isSelected, "an untouched widget is «تصميم وقار»")
        XCTAssertFalse(element("widgets.editor.tab.shape").exists, "the controls wait for «تعديل»")
        snapshot("71-widgets-editor-looks")
        element("widgets.editor.look.ivory").tap()
        XCTAssertTrue(element("widgets.editor.look.ivory").isSelected)
        element("widgets.editor.look.waqar").tap()
        XCTAssertTrue(element("widgets.editor.look.waqar").isSelected, "back to WAQAR's own with one tap")
        customizeWidget()
        snapshot("71-widgets-editor-times")
        // D287: the coming prayer's sky behind WAQAR's own drawing.
        element("widgets.editor.bg.sky").tap()
        XCTAssertTrue(element("widgets.editor.bg.sky").isSelected, "«سماء الوقت» on «تصميم وقار»")
        element("widgets.editor.tab.content").tap()
        XCTAssertTrue(element("widgets.editor.tile.city").waitForExistence(timeout: 5), "the content tiles")
        snapshot("72-widgets-editor-content")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element("widgets.hub").waitForExistence(timeout: 5))
        let khatma = element("widgets.card.khatma")
        reveal(khatma)
        khatma.tap()
        // Phase 2: every widget of the page is changed in its editor, «تقدّم الختمة» too.
        XCTAssertTrue(element("widgets.editor").waitForExistence(timeout: 10))
        customizeWidget()
        element("widgets.editor.tab.content").tap()
        XCTAssertTrue(element("widgets.editor.tile.juz").waitForExistence(timeout: 5), "its content tiles")
        snapshot("73-widgets-editor-khatma")
    }

    private func customizeWidget() {
        let button = app.buttons["widgets.editor.customize"]
        if button.waitForExistence(timeout: 2) {
            reveal(button)
            button.tap()
        }
        XCTAssertTrue(element("widgets.editor.tab.shape").waitForExistence(timeout: 5))
    }

    func testShareCardsShowEachKindWithShareActions() {
        launch()
        XCTAssertTrue(navigationIsReady())
        openTab("المزيد")
        let row = app.buttons["more.shareCards"]
        reveal(row)
        row.tap()
        let preview = element("share.preview")
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        // D224: the kinds, the strip of whole texts, the backgrounds, and no tab bar on this page.
        XCTAssertTrue(app.descendants(matching: .any)["share.texts"].exists, "the strip of texts")
        XCTAssertTrue(app.buttons["share.group.waqar"].exists && app.buttons["share.group.photos"].exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists && app.tabBars.firstMatch.isHittable, "the tab bar is hidden here")
        snapshot("50-share-ayah")
        for (id, name) in [("dua", "51-share-dua"), ("friday", "52-share-friday"), ("dhikr", "53-share-dhikr")] {
            app.buttons["share.kind." + id].tap()
            XCTAssertTrue(preview.waitForExistence(timeout: 5), id)
            snapshot(name)
        }
        // D102: duas and adhkar can use one of the bundled typefaces, in «الخط والشعار».
        app.buttons["share.tools"].tap()
        XCTAssertFalse(app.buttons["share.sheet"].exists, "the tools take the place of the share buttons")
        XCTAssertTrue(preview.exists, "the card stays")
        let amiri = app.buttons["share.font.amiri"]
        XCTAssertTrue(amiri.waitForExistence(timeout: 5))
        amiri.tap()
        XCTAssertTrue(amiri.isSelected)
        snapshot("54-share-font-amiri")
        app.buttons["share.font.system"].tap()
        app.buttons["share.tools.done"].tap()
        XCTAssertTrue(app.buttons["share.sheet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["share.copy"].exists, "«نسخ» was removed (D172)")
        XCTAssertFalse(app.buttons["share.instagram"].exists, "hidden until the Meta App ID is set")
    }

    func testWidgetDeepLinksOpenTheirTabs() {
        launch()
        XCTAssertTrue(navigationIsReady())
        app.open(URL(string: "waqar://quran")!)
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10))
        app.open(URL(string: "waqar://qibla")!)
        XCTAssertTrue(app.staticTexts["qibla.status"].waitForExistence(timeout: 10), "Qibla widget opens the compass")
        app.open(URL(string: "waqar://adhkar")!)
        XCTAssertTrue(app.staticTexts["adhkar.title"].waitForExistence(timeout: 10), "adhkar focus mode (D22)")
    }

    /// Ticks a page in the khatma's book, relaunches, verifies it, then takes the tick back; two ticks turn the leaf.
    func testKhatmaTicksPersistTurnTheLeafAndCanBeTakenBack() {
        launch()
        let summary = app.staticTexts["khatma.summary"]
        openKhatma()
        let first = khatmaTick(1), second = khatmaTick(2), third = khatmaTick(3)
        // Normalize: a run that stopped halfway leaves its ticks.
        let back = app.buttons["الصفحتان السابقتان"]
        if !first.waitForExistence(timeout: 5), back.isEnabled { back.tap() }
        for tick in [first, second] where tick.waitForExistence(timeout: 5) && tick.value as? String == "مؤكدة" { tick.tap() }
        XCTAssertTrue(first.waitForExistence(timeout: 10), "a new khatma opens on the first two pages")
        expectation(for: NSPredicate { _, _ in self.plain(summary.label).hasPrefix("0 ") }, evaluatedWith: summary)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(plain(summary.label).hasPrefix("0 "), "starts at zero: \(plain(summary.label))")
        XCTAssertTrue(plain(summary.label).contains("604"))
        first.tap()
        expectation(for: NSPredicate { _, _ in self.plain(summary.label).hasPrefix("1 ") }, evaluatedWith: summary)
        waitForExpectations(timeout: 10)
        snapshot("06-quran-khatma-ticked")

        app.terminate()
        launch()
        openKhatma()
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(summary.label).hasPrefix("1 "), "the tick survived relaunch: \(plain(summary.label))")
        second.tap()
        XCTAssertTrue(third.waitForExistence(timeout: 10), "both ticked: the leaf turns")
        snapshot("06-quran-khatma-turned")
        app.buttons["الصفحتان السابقتان"].tap()
        for tick in [first, second] {
            XCTAssertTrue(tick.waitForExistence(timeout: 5))
            tick.tap()
        }
        expectation(for: NSPredicate { _, _ in self.plain(summary.label).hasPrefix("0 ") }, evaluatedWith: summary)
        waitForExpectations(timeout: 10)
    }

    /// A tick is a toggle to XCTest, not a plain button.
    private func khatmaTick(_ page: Int) -> XCUIElement { app.descendants(matching: .any)["khatma.tick.\(page)"].firstMatch }

    /// A tap on the dimmed page above a sheet closes it.
    private func closeSheet() { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap() }

    private func openKhatma() {
        openTab("القرآن")
        let action = app.buttons["quran.khatmaAction"]
        reveal(action)
        action.tap()
        XCTAssertTrue(app.staticTexts["khatma.summary"].waitForExistence(timeout: 10))
    }

    /// Accessibility text size: essential navigation and actions stay reachable.
    func testLargestAccessibilityTextKeepsEssentialControlsReachable() {
        launch(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        snapshot("07-home-accessibility-xxxl")
        for title in ["الرئيسية", "القرآن", "الأذكار", "القبلة", "المزيد"] {
            let tab = app.tabBars.buttons[title]
            XCTAssertTrue(tab.exists && tab.isHittable, "Home tab \(title) reachable")
        }
        openKhatma()
        reveal(khatmaTick(1))
        snapshot("08-quran-accessibility-xxxl")
        closeSheet()
        XCTAssertTrue(app.staticTexts["khatma.summary"].waitForNonExistence(timeout: 5), "the sheet closes")
        openTab("الصلاة")
        reveal(app.buttons["times.setLocation"])
        snapshot("09-prayer-accessibility-xxxl")
    }

    func testAfterPrayerPickerUsesPerformedPrayerAndCorrectSurahRepetitions() {
        launch()
        openTab("الأذكار")
        chooseAdhkarSection("أذكار بعد الصلاة")
        // When a valid city and calculation method are saved, WAQAR preselects the
        // last entered prayer. Without an available timetable it asks for manual choice.
        XCTAssertTrue(app.descendants(matching: .any)["adhkar.afterPrayerPrompt"].waitForExistence(timeout: 5) ||
                      app.staticTexts["adhkar.automaticPrayer"].exists)
        app.buttons["adhkar.afterPrayer.fajr"].tap()
        XCTAssertTrue(app.buttons["adhkar.restoreAutomaticPrayer"].exists,
                      "manual prayer selection can be reversed")
        XCTAssertTrue(app.buttons["adhkar.counter.AFTER_PRAYER_H66"].waitForExistence(timeout: 5))
        let fajrProgress = app.staticTexts["adhkar.progress"].label
        XCTAssertTrue(fajrProgress.contains("11"),
                      "Fajr includes both special H72 and H73 (the tasbih is four pages, D66)")
        app.buttons["adhkar.afterPrayer.dhuhr"].tap()
        let dhuhrProgress = app.staticTexts["adhkar.progress"].label
        XCTAssertTrue(dhuhrProgress.contains("9"),
                      "Dhuhr excludes H72 and H73")
    }

    func testAfterPrayerContextIsTimeBasedAndNeverClaimsItWasPerformed() {
        launch()
        openTab("الأذكار")
        chooseAdhkarSection("أذكار بعد الصلاة")
        if app.staticTexts["adhkar.automaticPrayer"].exists {
            XCTAssertFalse(app.staticTexts["adhkar.automaticPrayer"].label.contains("أُدّيت"))
            XCTAssertFalse(app.buttons["adhkar.restoreAutomaticPrayer"].exists,
                           "default is calculated automatically")
        } else {
            XCTAssertTrue(app.staticTexts["adhkar.automaticPrayerUnavailable"].exists)
            XCTAssertTrue(app.descendants(matching: .any)["adhkar.afterPrayerPrompt"].exists)
        }
    }

    /// Focus-mode regression: completion and current position are independent.
    /// The next action must select a real item, not an offset between two items.
    func testEveningAdhkarShowsCurrentPositionAndAdvancesToNextDhikr() {
        launch()
        openTab("الأذكار")
        chooseAdhkarSection("أذكار المساء")

        let position = app.staticTexts["adhkar.currentPosition"]
        XCTAssertTrue(position.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(position.label).contains("1") && plain(position.label).contains("23"),
                      "starts with current dhikr 1/23, separate from completed count")

        let first = app.buttons["adhkar.counter.EVENING_H75"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "first source-approved evening dhikr")
        first.tap() // one repeat; the dock auto-advances and aligns the next full page
        let next = app.buttons["adhkar.counter.EVENING_H76_112"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "next dhikr fully selected")
        let moved = NSPredicate(format: "label CONTAINS %@", "2")
        expectation(for: moved, evaluatedWith: position)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(plain(position.label).contains("2"), "current position updates to the second dhikr")
        snapshot("28-evening-adhkar-next-page")
    }

    /// D182 (owner, 2026-12-02, «د»): Ayat al-Kursi shows in full, its last words above the counter,
    /// with no scrolling; «أ+» picks a larger size for every dhikr and «أ−» goes back to no enlargement.
    func testAyatAlKursiFitsAboveTheCounterAndTheTextSizeCanGrow() {
        launch()
        openTab("الأذكار")
        chooseAdhkarSection("أذكار الصباح")
        let counter = app.buttons["adhkar.counter.MORNING_H75"]
        XCTAssertTrue(counter.waitForExistence(timeout: 10), "Ayat al-Kursi is the first morning dhikr")
        let position = app.staticTexts["adhkar.currentPosition"]
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        let size = app.descendants(matching: .any)["adhkar.textSize"]
        XCTAssertTrue(size.waitForExistence(timeout: 5), "«أ−» «أ+» beside the position")
        // The control is one VoiceOver element, so tap its ends: «أ−» is on the leading side (right in
        // Arabic), «أ+» on the trailing side.
        let rightToLeft = position.frame.midX > size.frame.midX
        func tap(plus: Bool) {
            let leading: CGFloat = rightToLeft ? 0.88 : 0.12
            let dx = plus ? 1 - leading : leading
            size.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
        }
        // The choice is remembered between launches: start from no enlargement, the default.
        for _ in 0..<4 where !(size.value as? String ?? "").contains("بلا تكبير") { tap(plus: false) }
        XCTAssertTrue((size.value as? String ?? "").contains("بلا تكبير"), "fitting is the default")
        // Let the counter settle into its circle or bar before measuring.
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "counter settles")], timeout: 1.5)

        // The passage is the longest text that starts on this page (the pager may also hold the next).
        let top = position.frame.maxY, bottom = counter.frame.minY
        let passage = app.staticTexts.allElementsBoundByIndex
            .filter { $0.frame.minY >= top - 1 && $0.frame.minY < bottom }
            .max { $0.label.count < $1.label.count }
        XCTAssertNotNil(passage)
        if let passage {
            XCTAssertGreaterThan(passage.label.count, 200, "the verse itself, not a caption")
            XCTAssertLessThanOrEqual(passage.frame.maxY, counter.frame.minY + 1,
                                     "its last words sit above the counter, nothing cut off")
        }
        snapshot("29-adhkar-ayat-al-kursi-fits")

        tap(plus: true)
        let larger = NSPredicate(format: "value CONTAINS %@", "١١٢")
        expectation(for: larger, evaluatedWith: size)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(counter.exists, "the counter stays while the larger text scrolls")
        tap(plus: false)
        let fitting = NSPredicate(format: "value CONTAINS %@", "بلا تكبير")
        expectation(for: fitting, evaluatedWith: size)
        waitForExpectations(timeout: 5)
    }

    // MARK: - Phase 05: official Quran reader, reciters, safe area

    /// D212: the mushaf has its own bar in place of the navigation bar; it comes with a tap on the line above the
    /// page and goes again by itself. Shows it when it has gone, and gives the button asked for.
    private func readerControl(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let control = app.buttons[identifier]
        func ready(within seconds: TimeInterval) -> Bool {
            let deadline = Date().addingTimeInterval(seconds)
            repeat {
                if control.exists && control.isHittable { return true }
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            } while Date() < deadline
            return false
        }
        if ready(within: 2) { return control }
        // The bar may be fading out by itself right then, so a tap can land while it goes (and hide it): try a few times.
        for _ in 0..<6 {
            let head = app.staticTexts["reader.pageLabel"]
            if head.waitForExistence(timeout: 10) {
                // The middle of the line: a tap at its sides turns the page.
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: head.frame.midY)).tap()
            }
            if ready(within: 2) { return control }
        }
        XCTAssertTrue(control.waitForExistence(timeout: 1), "reader control \(identifier)", file: file, line: line)
        return control
    }

    /// Leaves the mushaf by its own back button.
    private func back() {
        leaveReader("reader.back")
    }

    /// The bar can fade by itself between finding a button and tapping it, so tap where the button was seen, and try
    /// again while the page is still open.
    private func leaveReader(_ identifier: String) {
        let page = app.staticTexts["reader.pageLabel"]
        for _ in 0..<3 {
            let frame = readerControl(identifier).frame
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            if page.waitForNonExistence(timeout: 4) { return }
        }
        XCTFail("the reader did not close with \(identifier)")
    }

    /// D272: the beads at the top of the adhkar page open «التسبيح», which counts and goes back.
    func testTasbihCountsAndGoesBack() {
        openTab("الأذكار")
        let beads = app.buttons["adhkar.tasbih"]
        XCTAssertTrue(beads.waitForExistence(timeout: 10), "the tasbih button")
        beads.tap()
        let counter = app.buttons["tasbih.counter"]
        XCTAssertTrue(counter.waitForExistence(timeout: 10), "the tasbih counter")
        XCTAssertTrue(app.staticTexts["tasbih.words"].exists, "the approved words")
        counter.tap()
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "1 "), evaluatedWith: counter)
        waitForExpectations(timeout: 5)
        app.buttons["tasbih.back"].tap()
        XCTAssertTrue(counter.waitForNonExistence(timeout: 5), "back on the adhkar page")
    }

    /// The adhkar sections live in one menu (D54): open it, pick the section, and wait for it to apply.
    private func chooseAdhkarSection(_ title: String) {
        let picker = app.buttons["adhkar.sectionPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "adhkar section menu")
        if !picker.label.contains(title) {
            picker.tap()
            let option = app.buttons[title]
            XCTAssertTrue(option.waitForExistence(timeout: 5), "section \(title) in the menu")
            option.tap()
        }
        let chosen = NSPredicate(format: "label CONTAINS %@", title)
        expectation(for: chosen, evaluatedWith: picker)
        waitForExpectations(timeout: 5)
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
        XCTAssertTrue(pageLabel().hasPrefix("الصفحة 2 "), "al-Baqarah starts on page 2: \(pageLabel())")
        snapshot("11-quran-reader-page-2")
        // A tap on the left edge turns one page, the right edge turns it back, and a pull turns one too.
        app.buttons["reader.edge.next"].tap()
        XCTAssertTrue(waitForPage("3"), "next page shown: \(pageLabel())")
        // The label changes before the turn has settled, and a tap during the turn is not taken: once more if so.
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        app.buttons["reader.edge.previous"].tap()
        if !waitForPage("2", timeout: 4) { app.buttons["reader.edge.previous"].tap() }
        XCTAssertTrue(waitForPage("2"), "previous page shown: \(pageLabel())")
        // D296: a pull to the right brings the next page, a flick is enough, and the other way goes back. Across the
        // page itself, away from its edges.
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.5))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.5))
        from.press(forDuration: 0.05, thenDragTo: to)
        XCTAssertTrue(waitForPage("3"), "one page for one pull: \(pageLabel())")
        app.swipeRight(velocity: .fast)
        XCTAssertTrue(waitForPage("4"), "one page for one flick: \(pageLabel())")
        snapshot("11b-quran-reader-page-4")
        to.press(forDuration: 0.05, thenDragTo: from)
        XCTAssertTrue(waitForPage("3"), "back one page: \(pageLabel())")
        back()
        let resume = app.staticTexts["quran.resumeLine"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(resume.label).contains("الصفحة 3"), "position saved: \(plain(resume.label))")

        app.terminate()
        launch()
        openTab("القرآن")
        XCTAssertTrue(app.staticTexts["quran.resumeLine"].waitForExistence(timeout: 10))
        XCTAssertTrue(plain(app.staticTexts["quran.resumeLine"].label).contains("الصفحة 3"), "restored after relaunch")
        app.buttons["quran.resume"].tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
        XCTAssertTrue(pageLabel().hasPrefix("الصفحة 3 "), "resume opens the saved page: \(pageLabel())")
    }

    /// Adds a bookmark from the reader, sees it on the Quran tab, deletes it.
    func testBookmarkCanBeAddedAndDeleted() {
        launch()
        openTab("القرآن")
        // Normalize: remove bookmarks left by an earlier run.
        let ribbon = app.buttons["bookmark.ribbon"].firstMatch
        openMarks()
        while app.buttons["bookmark.delete"].firstMatch.exists { app.buttons["bookmark.delete"].firstMatch.tap() }
        closeSheet()
        reveal(app.buttons["quran.index"])
        app.buttons["quran.index"].tap()
        XCTAssertTrue(app.buttons["surah.1"].waitForExistence(timeout: 10))
        app.buttons["surah.1"].tap()
        let add = readerControl("reader.bookmarkPage")
        add.tap()
        // The bar can fade by itself just before the tap lands, and then the page is not marked: once more if so.
        let marked = app.buttons.matching(identifier: "reader.bookmarkPage").matching(NSPredicate(format: "label BEGINSWITH %@", "إزالة")).firstMatch
        if !marked.waitForExistence(timeout: 4) { readerControl("reader.bookmarkPage").tap() }
        // The same button takes the bookmark away again (owner, 2026-12-19), then adds it back.
        let removing = NSPredicate(format: "label BEGINSWITH %@", "إزالة"), adding = NSPredicate(format: "label BEGINSWITH %@", "إضافة")
        for state in [removing, adding] {
            expectation(for: state, evaluatedWith: add)
            waitForExpectations(timeout: 10)
            add.tap()
        }
        expectation(for: removing, evaluatedWith: add)
        waitForExpectations(timeout: 10)
        back()
        openMarks()
        let open = app.buttons["bookmark.open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), "bookmark listed on the Quran tab")
        snapshot("12-quran-bookmark")
        app.buttons["bookmark.delete"].firstMatch.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 5), "one tap takes it away")
        app.buttons["bookmark.undo"].tap()
        XCTAssertTrue(open.waitForExistence(timeout: 5), "and it can come back")
        app.buttons["bookmark.delete"].firstMatch.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 5))
        XCTAssertFalse(ribbon.exists, "no page is left for it on the shelf")
    }

    private func openMarks() {
        let action = app.buttons["quran.bookmarksAction"]
        reveal(action)
        action.tap()
        XCTAssertTrue(text("العلامات المرجعية").waitForExistence(timeout: 10))
    }

    /// Offline search over the official text opens the matching page.
    func testOfflineSearchFindsTheOfficialVerse() {
        launch()
        openTab("القرآن")
        reveal(app.buttons["quran.index"])
        app.buttons["quran.index"].tap()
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

    /// D21: the Quran tab opens straight on the mushaf at the last reading position, and its menu
    /// leads back to the index, search, bookmarks and khatma.
    func testQuranTabOpensTheMushafAtTheLastPosition() {
        launch()
        openTab("القرآن")
        let index = app.buttons["quran.index"]
        reveal(index)
        index.tap()
        XCTAssertTrue(app.buttons["surah.2"].waitForExistence(timeout: 10))
        app.buttons["surah.2"].tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
        let opened = pageLabel()
        // Leave the mushaf the way a reader does (back to the hub).
        back()

        openTab("الرئيسية")
        openTab("القرآن", quranHub: false)
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10), "the tab opens on the mushaf")
        XCTAssertEqual(pageLabel(), opened, "at the last reading position")
        snapshot("25-quran-tab-mushaf")

        // The bar can go by itself between finding the button and the tap: this taps its place and tries again.
        leaveReader("reader.hub")
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10), "the menu leads to the Quran hub")
    }

    /// The six approved reciters are all on the page, and all of them can play (D28; D132 put
    /// محمد صديق المنشاوي in place of عمر بن ضياء; D175 added علي جابر). Since D175 the chosen one leads
    /// in the card and the other five are in the row under it.
    func testRecitersListFiveApprovedNamesAndPlayOnlyVerifiedAudio() {
        launch()
        openTab("القرآن")
        // Only one recitations entry remains: the upper reading/listening tab.
        let mode = app.buttons["quran.mode.listening"]
        reveal(mode)
        mode.tap()
        let index = app.buttons["listen.index"]
        XCTAssertTrue(index.waitForExistence(timeout: 10))
        index.tap()
        let keys = ["yasser_aldossary", "muhammad_alminshawi", "badr_alturki", "maher_almuaiqly", "abdullah_albuayjan", "ali_jaber"]
        XCTAssertTrue(app.descendants(matching: .any)["recitations.reciterCard"].waitForExistence(timeout: 10), "the leading card")
        XCTAssertEqual(keys.filter { app.buttons["reciter.\($0)"].exists }.count, keys.count - 1,
                       "every reciter but the chosen one is in the row (D175)")
        if app.buttons["reciter.yasser_aldossary"].exists { app.buttons["reciter.yasser_aldossary"].tap() }
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "تشغيل")).firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(play.isEnabled, "verified MP3Quran tracks can play (D28)")
        snapshot("14-reciters")
    }

    /// D236: each recorded surah has a ♡ that adds it to «المفضلة», and a second tap takes it out again.
    func testSurahHeartAddsAndRemovesFavourite() {
        launch(extraArguments: ["-waqar.quran.mode", "listening"])
        openTab("القرآن")
        let index = app.buttons["listen.index"]
        XCTAssertTrue(index.waitForExistence(timeout: 10))
        index.tap()
        let heart = app.buttons["recitations.favorite.1"]
        XCTAssertTrue(heart.waitForExistence(timeout: 10), "الفاتحة has a heart")
        reveal(heart)
        let before = heart.label
        heart.tap()
        XCTAssertNotEqual(heart.label, before, "the heart changes after a tap")
        heart.tap()
        XCTAssertEqual(heart.label, before, "a second tap puts it back")
    }

    /// D41/D262: the Quran tab's listening side shows «متابعة الاستماع» and three tiles; the owner
    /// removed «القراء» (reciters are chosen by swiping the shelf).
    /// The mode comes from a launch argument, so the saved choice is never changed by this test.
    func testQuranListeningHomeShowsThreeTiles() {
        launch(extraArguments: ["-waqar.quran.mode", "listening"])
        openTab("القرآن")
        XCTAssertTrue(app.buttons["listen.resume"].waitForExistence(timeout: 10), "the reciter's main button")
        for id in ["listen.index", "listen.favorites", "listen.downloads"] {
            XCTAssertTrue(app.buttons[id].exists, "\(id) button")
        }
        XCTAssertFalse(app.buttons["listen.reciters"].exists, "«القراء» is gone")
        snapshot("26-quran-listening")
    }

    /// The approved Home verse is one tappable surface; do not require a tiny nested button.
    func testApprovedHomeDailyVerseOpensMushafWhenAvailable() {
        launch()
        let verseCard = app.buttons["home.dailyVerse"]
        reveal(verseCard)
        // The card is the last Home row and can scroll under the tab bar, where XCTest
        // still reports it hittable but the tap lands on the bar. Scroll it clear first.
        let tabBar = app.tabBars.firstMatch
        var scrolls = 0
        while tabBar.exists && verseCard.frame.maxY > tabBar.frame.minY && scrolls < 5 {
            app.swipeUp()
            scrolls += 1
        }
        // The official Quran may be content-gated on some test configurations.
        if verseCard.isEnabled {
            verseCard.tap()
            XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10),
                          "daily verse routes into the Quran reader (scrolls: \(scrolls), "
                          + "card: \(verseCard.exists ? "\(verseCard.frame)" : "gone"), "
                          + "bar: \(tabBar.exists ? "\(tabBar.frame)" : "gone"), "
                          + "quran hub: \(app.buttons["reader.hub"].exists), "
                          + "quran title: \(app.staticTexts["القرآن الكريم"].exists))")
        } else {
            XCTAssertTrue(verseCard.exists, "unavailable source stays honestly labelled")
        }
    }

    /// Reading is a Quran-only dashboard. No prayer strip and no duplicated recitations card.
    func testQuranReadingDashboardHasOneListeningEntryAndNoPrayerStrip() {
        launch(extraArguments: ["-waqar.quran.mode", "reading"])
        openTab("القرآن")
        XCTAssertTrue(app.buttons["quran.mode.reading"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["quran.mode.listening"].exists)
        XCTAssertTrue(app.buttons["quran.leaf"].firstMatch.exists, "the page reading stopped at")
        XCTAssertTrue(app.buttons["quran.resume"].exists)
        XCTAssertTrue(app.buttons["quran.index"].exists)
        XCTAssertFalse(app.buttons["quran.search"].exists, "the index and the search are one")
        XCTAssertTrue(app.buttons["quran.bookmarksAction"].exists)
        XCTAssertTrue(app.buttons["quran.khatmaAction"].exists)
        XCTAssertFalse(app.buttons["quran.dailyVerse"].exists, "«آية اليوم» stays on Home only")
        XCTAssertFalse(app.buttons["quran.recitations"].exists,
                       "no second recitations entry below the reading dashboard")
        XCTAssertFalse(app.staticTexts["مواقيت الصلاة"].exists)
    }

    /// The last content of every tab scrolls fully above the tab bar (safe area), and an interactive
    /// control near the bottom stays reachable.
    func testBottomContentScrollsClearOfTheTabBar() {
        launch()
        XCTAssertTrue(navigationIsReady())
        let cases: [(tab: String, last: XCUIElement, control: XCUIElement)] = [
            ("الرئيسية", app.buttons["home.dailyVerse"], app.buttons["home.adhkarCard"]),
            ("القرآن", app.buttons["quran.khatmaAction"], app.buttons["quran.index"]),
            // A short released section (D16) whose last element is the closing note.
            ("الأذكار", app.staticTexts["adhkar.endNote"], app.buttons["adhkar.sectionPicker"]),
            ("المزيد", app.staticTexts["more.version"], app.buttons["more.sources"]),
        ]
        for item in cases {
            openTab(item.tab)
            XCTAssertTrue(item.control.waitForExistence(timeout: 10), "\(item.tab) control exists")
            reveal(item.control)
            if item.tab == "الأذكار" {
                chooseAdhkarSection("أذكار بعد الصلاة")
                // After-prayer content now requires an explicit performed prayer when
                // no timetable is available. Choose Fajr so the focused pages exist.
                app.buttons["adhkar.afterPrayer.fajr"].tap()
            }
            // The adhkar section holds full texts (Ayat al-Kursi, three surahs), so it needs more swipes.
            for _ in 0..<(item.tab == "الأذكار" ? 14 : 6) { app.swipeUp() }
            XCTAssertTrue(item.last.waitForExistence(timeout: 5), "\(item.tab) last content exists")
            let activeBar = app.tabBars.firstMatch
            XCTAssertTrue(activeBar.exists, "navigation bar visible on \(item.tab)")
            XCTAssertLessThanOrEqual(item.last.frame.maxY, activeBar.frame.minY + 1,
                                     "\(item.tab): last content ends above the tab bar")
            XCTAssertTrue(item.last.isHittable, "\(item.tab): last content visible")
        }
    }

    // MARK: - Phase 06: city, prayer times, iqama, notifications, permissions

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    /// Picks a city from the bundled list with an offline search (ة/ه folding), sees real times and a
    /// live countdown, and finds the city again after relaunch.
    func testManualCityOfflineSearchShowsTimesAndSurvivesRelaunch() {
        launch()
        openTab("الصلاة")
        let setLocation = app.buttons["times.setLocation"]
        XCTAssertTrue(setLocation.waitForExistence(timeout: 10), "no times before a location")
        setLocation.tap()
        let way = app.buttons["settings.way.city"]
        reveal(way)
        way.tap()
        let choose = app.buttons["settings.chooseCity"]
        reveal(choose)
        choose.tap()
        let field = app.textFields["city.search"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("zzqx")
        XCTAssertTrue(element("city.noResults").waitForExistence(timeout: 5), "clear empty state")
        field.buttons.firstMatch.tap()   // clear
        field.typeText("جده")
        let result = app.buttons.matching(identifier: "city.result").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertTrue(plain(result.label).hasPrefix("جدة"), "Arabic folding found جدة: \(plain(result.label))")
        XCTAssertTrue(plain(result.label).contains("السعودية"), "country shown with each city")
        snapshot("15-city-picker")
        result.tap()
        openTab("الصلاة")
        XCTAssertTrue(app.buttons["settings.time.fajr"].waitForExistence(timeout: 10), "times are computed for the chosen city")
        XCTAssertFalse(app.buttons["times.setLocation"].exists)
        snapshot("16-prayer-jeddah")
        openTab("الرئيسية")
        XCTAssertTrue(element("next.prayerName").waitForExistence(timeout: 10))
        XCTAssertTrue(plain(element("home.city").label).contains("جدة"))
        snapshot("17-home-countdown")
        // Tapping a day time shows how long until it («بعد») or since it («قبل»); tapping again hides it.
        let dhuhr = app.buttons["home.time.dhuhr"]
        reveal(dhuhr)
        dhuhr.tap()
        let detail = element("home.timeDetail")
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "tapped time shows its distance from now")
        let detailLabel = plain(detail.label)
        // D131: the bubble reads «الظهر، بعد 34 د», «الظهر، قبل 3 ساعات» or «الظهر، الآن».
        XCTAssertTrue(["الظهر، بعد", "الظهر، قبل", "الظهر، الآن"].contains { detailLabel.hasPrefix($0) }, detailLabel)
        snapshot("18-home-time-detail")
        dhuhr.tap()
        XCTAssertTrue(detail.waitForNonExistence(timeout: 5), "second tap hides it")

        app.terminate()
        launch(resetPrayerSettings: false)
        openTab("الرئيسية")
        XCTAssertTrue(element("home.city").waitForExistence(timeout: 10))
        XCTAssertTrue(plain(element("home.city").label).contains("جدة"), "manual city survives relaunch")
    }

    /// D43: One premium home with six unique destinations, not both shortcuts and a
    /// duplicated navigation list. Today's times are a DATA preview, never fake clocks.
    func testMoreListsEachPrayerSettingOnce() {
        launch()
        openTab("المزيد")
        // D68/D69: the prayer entries sit in «المزيد» itself; no «الصلاة والموقع» page in between.
        let ids = ["more.prayerTimes", "settings.location", "more.notifications", "settings.sound"]
        for id in ids {
            let shortcut = app.buttons[id]
            reveal(shortcut)
            XCTAssertTrue(shortcut.exists, "\(id) must be a unique functional destination")
        }
        XCTAssertFalse(app.buttons["more.prayerSettings"].exists)
        XCTAssertFalse(app.buttons["settings.focus"].exists, "removed (D69)")
        XCTAssertFalse(app.buttons["settings.advanced"].exists, "removed (D69)")
        XCTAssertFalse(app.buttons["settings.prayerTimes"].exists, "one «مواقيت الصلاة» only")
        snapshot("29-prayer-settings-approved-overview")
    }

    /// D202: a long press on the iqama tile on «التنبيهات» opens the iqama page itself, no sheet between.
    private func openIqamaFromNotices() {
        let tile = app.buttons["notice.iqama"]
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "iqama tile")
        tile.press(forDuration: 0.8)
        XCTAssertFalse(app.buttons["notice.iqamaSettings"].waitForExistence(timeout: 2), "no settings sheet (D202)")
    }

    /// Iqama stays off until configured; a configured reminder survives relaunch and can be removed.
    func testIqamaSettingPersistsAcrossRelaunch() {
        launch()
        openTab("المزيد")
        // D69: iqama is set from «التنبيهات» → «تحديد مواعيد الإقامة».
        let notices = app.buttons["more.notifications"]
        reveal(notices)
        notices.tap()
        // D202: the iqama tile's long press opens «مواعيد الإقامة» itself.
        openIqamaFromNotices()
        // D125: one prayer at a time, chosen by swiping or its page dot; the switch sits at the bottom.
        let fajrChip = app.buttons["iqama.prayer.fajr"]
        XCTAssertTrue(fajrChip.waitForExistence(timeout: 10))
        fajrChip.tap()
        let fajr = app.switches["iqama.toggle.fajr"]
        XCTAssertTrue(fajr.waitForExistence(timeout: 10))
        XCTAssertEqual(fajr.value as? String, "0", "off until the user configures it")
        fajr.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["iqama.minutes.fajr"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["iqama.try"].exists)
        snapshot("18-iqama-settings")

        app.terminate()
        launch(resetPrayerSettings: false)
        openTab("المزيد")
        reveal(app.buttons["more.notifications"])
        app.buttons["more.notifications"].tap()
        openIqamaFromNotices()
        XCTAssertTrue(app.buttons["iqama.prayer.fajr"].waitForExistence(timeout: 10))
        app.buttons["iqama.prayer.fajr"].tap()
        let restored = app.switches["iqama.toggle.fajr"]
        XCTAssertTrue(restored.waitForExistence(timeout: 10))
        XCTAssertEqual(restored.value as? String, "1", "configured iqama survived relaunch")
        restored.switches.firstMatch.tap()
        XCTAssertEqual(restored.value as? String, "0", "and can be deleted")
    }

    /// The notification screen reports iOS's real permission (never granted in UI tests) and does
    /// not pre-enable any category before permission is granted.
    func testNotificationSettingsShowTheRealPermissionState() {
        launch()
        openTab("المزيد")
        let link = app.buttons["more.notifications"]
        reveal(link)
        link.tap()
        let status = element("notifications.status")
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(plain(status.label), "لم يُطلب الإذن بعد.")
        // D128: each kind is a tile; its value says whether it is on.
        let adhan = app.buttons["notice.adhan"]
        XCTAssertTrue(adhan.waitForExistence(timeout: 5))
        XCTAssertEqual(adhan.value as? String, "متوقف", "no category is enabled before permission")
        snapshot("19-notification-settings")
    }

    /// Location permission is requested only after the user's tap; after a denial the app explains
    /// it and offers iOS Settings instead of asking again.
    func testLocationDenialOffersSettingsWithoutRepeatedPrompts() {
        app.resetAuthorizationStatus(for: .location)
        launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.firstMatch.waitForExistence(timeout: 2), "no prompt before a choice")
        openTab("المزيد")
        let location = app.buttons["settings.location"]
        reveal(location)
        location.tap()
        let automatic = app.buttons["settings.way.automatic"]
        reveal(automatic)
        automatic.tap()
        let use = app.buttons["settings.locationWhenInUse"]
        reveal(use)
        use.tap()
        let alert = springboard.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "iOS asks only after the tap")
        let deny = alert.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "Don", "عدم")).firstMatch
        XCTAssertTrue(deny.exists)
        deny.tap()
        XCTAssertTrue(app.buttons["settings.openSystemSettings"].waitForExistence(timeout: 10), "iOS Settings path offered")
        app.buttons["settings.locationWhenInUse"].tap()
        XCTAssertFalse(springboard.alerts.firstMatch.waitForExistence(timeout: 3), "no repeated prompt after denial")
        snapshot("20-location-denied")
        app.resetAuthorizationStatus(for: .location)
    }

    /// Reader at the largest text size: the page scrolls under the navigation bar, not the status bar,
    /// and the search field still accepts Arabic.
    func testQuranReaderAndSearchAtLargestTextSize() {
        launch(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        openTab("القرآن")
        reveal(app.buttons["quran.index"])
        app.buttons["quran.index"].tap()
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("رب العالمين")
        XCTAssertTrue(app.buttons["search.result"].firstMatch.waitForExistence(timeout: 10))
        snapshot("21-quran-search-xxxl")
        app.buttons["search.result"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10))
        let opened = pageLabel()
        app.swipeUp()
        app.swipeUp()
        // D212: the whole page is on the screen, so it does not scroll, and an upward swipe does not turn it.
        XCTAssertEqual(pageLabel(), opened, "the page stays")
        XCTAssertTrue(readerControl("reader.back").exists, "the reader's bar comes back with a tap")
        snapshot("22-reader-scrolled-xxxl")
    }

    // MARK: - Nearby mosques removed (D144)

    /// The owner removed the feature: no «المساجد» tile on Home.
    func testHomeHasNoNearbyMosquesShortcut() {
        launch()
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["home.qibla"].exists || app.buttons["القبلة"].exists)
        XCTAssertFalse(app.buttons["المساجد"].exists, "nearby mosques was removed (D144)")
    }

    // MARK: - Phase 07: widget deep links

    /// Widget links open the exact reader page; malformed or hostile links never guess a page.
    func testWidgetDeepLinksOpenReaderPagesAndRejectMalformedRoutes() {
        launch()
        XCTAssertTrue(navigationIsReady())
        app.open(URL(string: "waqar://quran/page/50")!)
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForExistence(timeout: 10), "reader opened by the link")
        XCTAssertTrue(pageLabel().hasPrefix("الصفحة 50 "), "exact page: \(pageLabel())")
        snapshot("23-deeplink-quran-page-50")
        app.open(URL(string: "waqar://quran/page/9999")!)
        XCTAssertTrue(text("القرآن الكريم").waitForExistence(timeout: 10), "an out-of-range page opens the Quran tab")
        XCTAssertTrue(app.staticTexts["reader.pageLabel"].waitForNonExistence(timeout: 5), "an out-of-range page is not guessed")
        app.open(URL(string: "waqar://evil.example.com/quran/page/5")!)
        XCTAssertTrue(text("الصلاة القادمة").waitForExistence(timeout: 10), "an unknown host opens Home")
        app.open(URL(string: "waqar://qibla")!)
        XCTAssertTrue(app.staticTexts["qibla.status"].waitForExistence(timeout: 10), "Qibla widget opens the real compass, not the Prayer placeholder")
    }
}
