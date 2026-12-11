import UIKit
import UserNotifications
import WebKit
import XCTest

@MainActor
final class ProductFlows: XCTestCase {
    private func findWebView(_ view: UIView) -> WKWebView? {
        if let web = view as? WKWebView { return web }
        for child in view.subviews {
            if let web = findWebView(child) { return web }
        }
        return nil
    }

    private func productView() async throws -> WKWebView {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.yeonsik.note")
        let deadline = Date().addingTimeInterval(40)
        var main: WKWebView?
        while main == nil && Date() < deadline {
            let sceneWindows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
            let windows = sceneWindows.isEmpty ? UIApplication.shared.windows : sceneWindows
            for window in windows {
                guard let candidate = findWebView(window),
                      (try? await candidate.evaluateJavaScript("!!document.querySelector('[aria-label=\"주요 화면\"]')")) as? Bool == true else { continue }
                main = candidate
                break
            }
            if main == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        }
        return try XCTUnwrap(main, "The archived Personal OS app did not render its main WKWebView")
    }

    private func runFlow(_ name: String) async throws {
        let web = try await productView()
        let resource = try XCTUnwrap(Bundle(for: ProductFlows.self).url(forResource: "flows", withExtension: "js"))
        let source = try String(contentsOf: resource, encoding: .utf8)
        do {
            let result = try await web.callAsyncJavaScript(source, arguments: ["flow": name], in: nil, contentWorld: .page)
            XCTAssertEqual(result as? String, name)
        } catch {
            let error = error as NSError
            let reason = error.userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription
            let screen = try? await web.evaluateJavaScript("document.body.innerText.slice(-1200)")
            throw NSError(domain: "PersonalOSWebTests", code: error.code, userInfo: [
                NSLocalizedDescriptionKey: "\(name): \(reason)\n\(screen as? String ?? "")",
            ])
        }
    }

    func testMemoAndTaskEditsCompletionAndDeletion() async throws { try await runFlow("records") }
    func testTaskPlanningRecurrenceAndReorder() async throws { try await runFlow("planning") }
    func testCalendarHealthAndAppearance() async throws { try await runFlow("overview") }
    func testProjectWorkspaceAndWorkstreamEdits() async throws { try await runFlow("projects") }
    func testPrepareNotificationTime() async throws { try await runFlow("notificationTime") }

    private func notificationRequests(count: Int) async throws -> [UNNotificationRequest] {
        let deadline = Date().addingTimeInterval(15)
        var matching: [UNNotificationRequest] = []
        repeat {
            let requests: [UNNotificationRequest] = await withCheckedContinuation { continuation in
                UNUserNotificationCenter.current().getPendingNotificationRequests { continuation.resume(returning: $0) }
            }
            matching = requests.filter { $0.content.body.contains("iOS native deadline fixture") }
            if matching.count == count { break }
            try await Task.sleep(nanoseconds: 150_000_000)
        } while Date() < deadline
        XCTAssertEqual(matching.count, count, "System pending requests: \(matching.map { $0.identifier })")
        return matching
    }

    func testSystemNotificationRequestsAndTaskCompletion() async throws {
        try await runFlow("createDeadline")
        let requests = try await notificationRequests(count: 4)
        XCTAssertEqual(Set(requests.map { $0.content.title }), Set(["Personal OS · D-day", "Personal OS · D-1",
                                                                    "Personal OS · D-2", "Personal OS · D-3"]))
        for request in requests {
            let trigger = try XCTUnwrap(request.trigger as? UNTimeIntervalNotificationTrigger)
            XCTAssertFalse(trigger.repeats)
            XCTAssertGreaterThan(try XCTUnwrap(trigger.nextTriggerDate()), Date())
        }
        try await runFlow("completeDeadline")
        _ = try await notificationRequests(count: 0)
    }

    func testAccessibilityDynamicTypeResizesHome() async throws {
        let web = try await productView()
        let window = try XCTUnwrap(web.window)
        XCTAssertTrue(window.traitCollection.preferredContentSizeCategory.isAccessibilityCategory)
        let nativeSize = UIFont.preferredFont(forTextStyle: .body, compatibleWith: window.traitCollection).pointSize
        let size = try await web.evaluateJavaScript("parseFloat(getComputedStyle(document.documentElement).fontSize)")
        let cssSize = try XCTUnwrap(size as? NSNumber)
        XCTAssertEqual(cssSize.doubleValue, Double(nativeSize), accuracy: 1.0)
        let screen = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let screenshot = XCTAttachment(image: screen)
        screenshot.name = "iOS 27 Home Accessibility Text"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
