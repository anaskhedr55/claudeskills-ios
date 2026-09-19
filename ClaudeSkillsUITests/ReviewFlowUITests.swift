import XCTest

// MARK: - ReviewFlowUITests
//
// End-to-end verification of the 1.0.2 rating + copy behavior. These tests
// are ORDER- AND STATE-DEPENDENT by design: the host runner (see the release
// notes / CI script) resets the app's UserDefaults between invocations with
// `simctl spawn <udid> defaults …` and runs each test in its own
// `xcodebuild test-without-building -only-testing:` call.
//
//   A. fresh install      → first Copy shows the native review sheet, once
//   B. review flags reset → Open in Claude copies first and triggers the
//                           same one-shot review logic
//   C. legacy defaults    → a user prompted under the 1.0.x open-count
//                           logic is never prompted again; Settings has a
//                           Rate Prompt Mint row
//
// The review sheet is Apple's own (`AppStore.requestReview`), which in
// development builds is always displayed — its "Not Now" button is the
// hook these tests key on.

final class ReviewFlowUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Scenario A: brand-new user

    func testA_firstCopyShowsReviewSheetExactlyOnce() throws {
        let app = XCUIApplication()
        app.launch()

        completeOnboardingIfNeeded(app)
        openFirstSkillDetail(app)

        // First successful Copy → native review sheet.
        tapCopy(app)
        dismissReviewSheet(app, context: "after the first Copy")

        // Second Copy → never asked again.
        tapCopy(app)
        XCTAssertFalse(notNowButton(app).waitForExistence(timeout: 5),
                       "review sheet reappeared on a second Copy")
    }

    // MARK: - Scenario B: Open in Claude counts as the first Copy

    func testB_openInClaudeCopiesAndTriggersReview() throws {
        let app = XCUIApplication()
        app.launch()

        completeOnboardingIfNeeded(app)
        openFirstSkillDetail(app)

        app.buttons["Open in Claude"].tap()

        // No Claude app in the simulator → the fallback alert proves the
        // prompt landed on the pasteboard before the open attempt.
        let fallback = app.alerts["Copied to Clipboard"]
        XCTAssertTrue(fallback.waitForExistence(timeout: 6),
                      "Open in Claude did not copy the prompt (fallback alert missing)")

        // The same usage event drives the review request. The sheet arrives
        // on its own window over the alert, so dismiss it first.
        dismissReviewSheet(app, context: "after Open in Claude")
        if fallback.exists {
            fallback.buttons["OK"].tap()
        }
    }

    // MARK: - Scenario C: legacy user migration + Settings row

    func testC_legacyPromptedUserIsNeverPromptedAgain_andSettingsHasRateRow() throws {
        let app = XCUIApplication()
        app.launch()

        completeOnboardingIfNeeded(app)
        openFirstSkillDetail(app)

        // Host pre-set `lastReviewedAppVersion` — the 1.0.x prompter's flag.
        tapCopy(app)
        XCTAssertFalse(notNowButton(app).waitForExistence(timeout: 5),
                       "a user already prompted under 1.0.x was prompted again")

        // Settings → Rate Prompt Mint (native App Store write-review link).
        app.tabBars.buttons["Settings"].tap()
        let rateRow = app.buttons["Rate Prompt Mint"]
        _ = rateRow.waitForExistence(timeout: 4)
        if !rateRow.exists {
            // The row sits below the fold on smaller devices.
            app.swipeUp()
            app.swipeUp()
        }
        XCTAssertTrue(rateRow.waitForExistence(timeout: 4),
                      "Settings is missing the Rate Prompt Mint row")
    }

    // MARK: - Helpers

    private func completeOnboardingIfNeeded(_ app: XCUIApplication) {
        let skip = app.buttons["Skip"]
        if skip.waitForExistence(timeout: 6) {
            skip.tap()
        }
        XCTAssertTrue(app.tabBars.buttons["Categories"].waitForExistence(timeout: 10),
                      "main tab bar did not appear after onboarding")
    }

    private func openFirstSkillDetail(_ app: XCUIApplication) {
        app.tabBars.buttons["Categories"].tap()

        let firstCategory = app.scrollViews.buttons.firstMatch
        XCTAssertTrue(firstCategory.waitForExistence(timeout: 10),
                      "no category card found")
        firstCategory.tap()

        // The first cell is the pinned subcategory header; the skill rows are
        // the buttons inside the list's collection view.
        let openInClaude = app.buttons["Open in Claude"]
        let firstRow = app.collectionViews.buttons.firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 6), "no skill row found")
        firstRow.tap()
        XCTAssertTrue(openInClaude.waitForExistence(timeout: 10),
                      "did not reach SkillDetailView")
    }

    private func tapCopy(_ app: XCUIApplication) {
        // The button briefly relabels to "Prompt copied to clipboard" after a
        // tap, so match either state. Pasteboard content is asserted from the
        // host runner (simctl pbpaste) — not here, where reading the shared
        // pasteboard would trip the iOS paste-permission alert.
        let copy = app.buttons.matching(NSPredicate(
            format: "label == %@ OR label == %@", "Copy prompt", "Prompt copied to clipboard"
        )).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 6), "Copy button not found")
        copy.tap()
    }

    /// The system review sheet's dismiss button. Localized builds under test
    /// run in English, where the button is titled "Not Now".
    private func notNowButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["Not Now"]
    }

    /// Waits for the review sheet, then taps Not Now until it is really gone —
    /// a tap during the slide-in animation can land on nothing.
    private func dismissReviewSheet(_ app: XCUIApplication, context: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        let notNow = notNowButton(app)
        XCTAssertTrue(notNow.waitForExistence(timeout: 8),
                      "review sheet did not appear \(context)", file: file, line: line)
        for _ in 0..<3 {
            notNow.tap()
            let gone = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == false"), object: notNow)
            if XCTWaiter().wait(for: [gone], timeout: 3) == .completed { return }
        }
        XCTFail("review sheet did not dismiss \(context)", file: file, line: line)
    }
}
