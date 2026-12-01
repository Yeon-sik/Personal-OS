import XCTest

final class CaptureTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.yeonsik.note")

    func capture(memo: Bool, text: String) {
        let open = app.buttons["빠른 입력 열기"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 50), app.debugDescription)
        open.tap()
        let field = app.webViews.descendants(matching: .any).matching(identifier: "할 일 입력").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["저장"].firstMatch.waitForExistence(timeout: 35), app.debugDescription)
        field.tap()
        field.typeText((memo ? "#memo " : "") + text + "\n")
        let dismissed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)
        wait(for: [dismissed], timeout: 12)
        app.terminate()
    }

    func testEditorHasAnIsolatedLocalKeychainAndCanReturnHome() {
        continueAfterFailure = false
        app.launch()
        let settings = app.buttons["설정"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 35), app.debugDescription)
        settings.tap()
        let open = app.buttons["Supabase 데이터 편집기 열기"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 12), app.debugDescription)
        open.tap()
        let field = app.secureTextFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
        field.tap()
        field.typeText("local-smoke-only")
        app.buttons["저장"].firstMatch.tap()
        let saved = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "저장됨")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 12), app.debugDescription)
        app.buttons["편집기 닫기"].firstMatch.tap()
        XCTAssertTrue(open.waitForExistence(timeout: 12), app.debugDescription)
        open.tap()
        XCTAssertTrue(saved.waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["삭제"].firstMatch.tap()
        app.buttons["편집기 닫기"].firstMatch.tap()
        XCTAssertTrue(open.waitForExistence(timeout: 12), app.debugDescription)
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
        app.webViews.descendants(matching: .any).matching(identifier: "메모").firstMatch.tap()
        let note = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", "Local smoke memo", "Local smoke memo")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10), app.debugDescription)
        app.terminate()
    }
}
