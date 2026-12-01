import XCTest

/// Reproduces the empty chat sheet reported on 1.4 (1 Dec 2026): the home
/// page ticker shows messages, the sheet shows nothing. Opens the sheet on
/// the live chat and attaches screenshots plus where the message rows sit,
/// so the log tells whether they are missing or only scrolled off screen.
/// Run by `.github/workflows/chat-repro.yml`; skipped by the regular UI tests.
final class ChatSheetReproTests: XCTestCase {
    func testChatSheetShowsMessages() {
        let app = XCUIApplication()
        app.launchArguments += ["-autoplayEnabled", "NO", "-statsDryRun", "YES", "-app.language", "cs"]
        app.launch()
        XCTAssertTrue(app.buttons["tab.0"].waitForExistence(timeout: 60))
        sleep(6) // splash, chat load

        let open = app.buttons["chat.open"]
        for _ in 0..<6 where !(open.exists && open.isHittable) { app.swipeUp() }
        capture(app, "0 home")
        XCTAssertTrue(open.waitForExistence(timeout: 10), "no chat card\n\(app.debugDescription)")
        print("open frame", open.frame)
        open.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.1)).tap()
        sleep(3)
        if !app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH 'Napiš'")).firstMatch.exists {
            app.staticTexts["Chat"].firstMatch.tap()
            sleep(3)
        }
        capture(app, "1 sheet opened")
        report(app, "opened")

        sleep(5)
        capture(app, "2 sheet after 8 s")
        report(app, "after 8 s")

        // Scroll the stream up (older messages).
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        mid.press(forDuration: 0.1, thenDragTo: mid.withOffset(CGVector(dx: 0, dy: 250)))
        sleep(2)
        capture(app, "3 scrolled up")
        report(app, "scrolled up")

        mid.press(forDuration: 0.1, thenDragTo: mid.withOffset(CGVector(dx: 0, dy: -600)))
        sleep(2)
        capture(app, "4 scrolled down")
        report(app, "scrolled down")
    }

    /// The app stays open while the show on air changes (as on Pufaz's
    /// phone): the sheet is opened before the change and after it.
    func testChatSheetAcrossShowChange() {
        let app = XCUIApplication()
        app.launchArguments += ["-autoplayEnabled", "NO", "-statsDryRun", "YES", "-app.language", "cs"]
        app.launch()
        XCTAssertTrue(app.buttons["tab.0"].waitForExistence(timeout: 60))
        sleep(6)
        openSheet(app)
        let before = subtitle(app)
        capture(app, "A before \(before)")
        report(app, "A before")
        closeSheet(app)
        // Up to 70 minutes for the next show.
        var after = before
        for _ in 0..<14 {
            sleep(300)
            openSheet(app)
            after = subtitle(app)
            capture(app, "B poll \(after)")
            if after != before { break }
            closeSheet(app)
        }
        report(app, "B changed")
        closeSheet(app)
        sleep(120)
        openSheet(app)
        capture(app, "C 2 min after change")
        report(app, "C after")
    }

    private func openSheet(_ app: XCUIApplication) {
        let open = app.buttons["chat.open"]
        for _ in 0..<6 where !(open.exists && open.isHittable) { app.swipeUp() }
        open.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.1)).tap()
        sleep(3)
    }

    private func closeSheet(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 700)))
        sleep(2)
    }

    /// The sheet header's "Show · Host" line.
    private func subtitle(_ app: XCUIApplication) -> String {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' · '")).firstMatch.label
    }

    /// Prints the texts in the window with their frames: are message rows
    /// there, and are they on screen?
    private func report(_ app: XCUIApplication, _ step: String) {
        let screen = app.windows.firstMatch.frame
        let texts = app.staticTexts.allElementsBoundByIndex
        var lines: [String] = []
        for t in texts.prefix(120) {
            let f = t.frame
            let on = screen.intersects(f) ? "on " : "OFF"
            lines.append("[repro \(step)] \(on) y=\(Int(f.minY)) h=\(Int(f.height)) \(t.label.prefix(60))")
        }
        let text = "[repro \(step)] screen \(screen), \(texts.count) texts\n" + lines.joined(separator: "\n")
            + "\n\n" + app.debugDescription
        let attachment = XCTAttachment(string: text)
        attachment.name = "report \(step)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
