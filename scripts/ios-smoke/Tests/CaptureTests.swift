import XCTest

final class CaptureTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.yeonsik.note")

    // WKWebView exposes controls outside the nested Settings scroll panel to XCTest.
    // Scroll that panel until the target is physically above the bottom navigation.
    func revealInSettings(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 12), app.debugDescription)
        let bounds = app.frame
        let top = bounds.minY + bounds.height * 0.18
        let bottom = bounds.minY + bounds.height * 0.8
        for _ in 0..<12 {
            let y = element.frame.midY
            if (top...bottom).contains(y) && element.isHittable { return }
            let movingDown = y > bottom
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: movingDown ? 0.72 : 0.36))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: movingDown ? 0.36 : 0.72))
            start.press(forDuration: 0.1, thenDragTo: end)
        }
        XCTFail("Settings control is outside the visible panel: \(element). \(app.debugDescription)")
    }

    func capture(memo: Bool, text: String) {
        let open = app.buttons["빠른 입력 열기"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 50), app.debugDescription)
        open.tap()
        let field = app.webViews.descendants(matching: .any).matching(identifier: "할 일 입력").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        let save = app.buttons["저장"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 35), app.debugDescription)
        field.tap()
        field.typeText((memo ? "#memo " : "") + text)
        let done = app.toolbars.buttons["Done"].firstMatch
        if done.exists && done.isHittable { done.tap() }
        XCTAssertTrue(save.isEnabled, app.debugDescription)
        save.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 12), .completed, app.debugDescription)
        app.terminate()
    }

    func testEditorHasAnIsolatedLocalKeychainAndCanReturnHome() {
        continueAfterFailure = false
        app.launch()
        let settings = app.buttons["설정"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 35), app.debugDescription)
        settings.tap()
        let open = app.buttons["Supabase 데이터 편집기 열기"].firstMatch
        revealInSettings(open)
        open.tap()
        let field = app.secureTextFields["Supabase PAT"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
        field.tap()
        field.typeText("local-smoke-only")
        app.buttons["저장"].firstMatch.tap()
        let saved = app.staticTexts["저장됨"].firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 12), app.debugDescription)
        let close = app.buttons["편집기 닫기"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10), app.debugDescription)
        close.tap()
        revealInSettings(open)
        open.tap()
        XCTAssertTrue(saved.waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["삭제"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["PAT 필요"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        close.tap()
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

    func testVaultCanOpenAndCancelNativeFolderPicker() {
        continueAfterFailure = false
        app.launch()
        let settings = app.buttons["설정"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 35), app.debugDescription)
        settings.tap()
        let choose = app.buttons["폴더 선택"].firstMatch
        revealInSettings(choose)
        choose.tap()
        // UIDocumentPickerViewController runs in the simulator's system language.
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "취소"])).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 15), app.debugDescription)
        cancel.tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: cancel)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, app.debugDescription)
        XCTAssertTrue(choose.isEnabled, app.debugDescription)
        app.terminate()
    }
}
