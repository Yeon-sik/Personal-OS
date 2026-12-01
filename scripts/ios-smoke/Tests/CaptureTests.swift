import XCTest

final class CaptureTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.yeonsik.note")

    func capture(memo: Bool, text: String) {
        let open = app.buttons["빠른 입력 열기"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 50), app.debugDescription)
        open.tap()
        if memo { app.buttons["메모"].firstMatch.tap() }
        let field = app.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        field.typeText(text + "\n")
        let dismissed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)
        wait(for: [dismissed], timeout: 12)
        app.terminate()
    }

    func testSaveTerminateAndReopen() {
        continueAfterFailure = false
        app.launch()
        capture(memo: true, text: "Local smoke memo")
        app.launch()
        capture(memo: false, text: "Local smoke task")
        app.launch()
        let records = app.buttons["기록"].firstMatch
        XCTAssertTrue(records.waitForExistence(timeout: 30), app.debugDescription)
        records.tap()
        app.buttons["메모"].firstMatch.tap()
        let note = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", "Local smoke memo", "Local smoke memo")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10), app.debugDescription)
        app.terminate()
    }
}
