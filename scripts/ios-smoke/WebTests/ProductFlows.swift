import UIKit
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
        let result = try await web.callAsyncJavaScript(source, arguments: ["flow": name], in: nil, contentWorld: .page)
        XCTAssertEqual(result as? String, name)
    }

    func testMemoAndTaskEditsCompletionAndDeletion() async throws { try await runFlow("records") }
    func testTaskPlanningRecurrenceAndReorder() async throws { try await runFlow("planning") }
    func testCalendarHealthAndAppearance() async throws { try await runFlow("overview") }
    func testProjectWorkspaceAndWorkstreamEdits() async throws { try await runFlow("projects") }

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
