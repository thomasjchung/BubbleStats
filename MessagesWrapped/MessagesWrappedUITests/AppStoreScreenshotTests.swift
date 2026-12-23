import XCTest

/// Captures App Store screenshots from the sample chat.db (appstore/sample/chat.db).
/// Set SCREENSHOT_DIR in the test environment to choose where PNGs go.
final class AppStoreScreenshotTests: XCTestCase {
    private var outDir: String {
        ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? NSTemporaryDirectory()
    }

    private func snap(_ name: String, wait: TimeInterval = 1.6) {
        Thread.sleep(forTimeInterval: wait)
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent("\(name).png"))
    }

    private func button(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.buttons.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func wrap(_ app: XCUIApplication, chat: String, prefix: String, cards: Int) {
        let row = button(app, containing: chat)
        XCTAssertTrue(row.waitForExistence(timeout: 20), "no row \(chat)")
        row.tap()
        let go = button(app, containing: "Wrap it")
        XCTAssertTrue(go.waitForExistence(timeout: 10))
        go.tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 60))
        for i in 0..<cards {
            snap(String(format: "%@-%02d", prefix, i), wait: 2.2)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5)).tap()
        }
        app.buttons["Close"].tap()
    }

    @MainActor
    func testCaptureStories() throws {
        let app = XCUIApplication()
        app.launch()
        snap("onboarding", wait: 2.5)
        let skip = app.buttons["Skip"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        let reuse = button(app, containing: "Use last import")
        XCTAssertTrue(reuse.waitForExistence(timeout: 10))
        reuse.tap()
        XCTAssertTrue(button(app, containing: "Maya").waitForExistence(timeout: 30))
        snap("picker", wait: 2.0)
        wrap(app, chat: "Maya", prefix: "maya", cards: 22)
        wrap(app, chat: "Roomies", prefix: "group", cards: 22)
    }

    @MainActor
    func testCapturePaywall() throws {
        let app = XCUIApplication()
        // Start locked: no credits, no unlocked chats (argument domain overrides saved defaults).
        app.launchArguments += ["-com.MessagesWrapped.credits", "0",
                                "-com.MessagesWrapped.unlockedContacts", "()"]
        app.launch()
        let reuse = button(app, containing: "Use last import")
        XCTAssertTrue(reuse.waitForExistence(timeout: 10))
        reuse.tap()
        let row = button(app, containing: "Jordan Lee")
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
        snap("paywall", wait: 2.5)
    }
}
