import ObjectiveC
import UIKit

// Tauri owns the application delegate. Add only the optional shortcut selector.
private final class ShortcutCallback: NSObject {
    @objc func application(_ application: UIApplication, performActionFor item: UIApplicationShortcutItem,
                           completionHandler: @escaping (Bool) -> Void) {
        completionHandler(QuickCaptureShortcut.receive(item))
    }
    @objc func windowScene(_ scene: UIWindowScene, performActionFor item: UIApplicationShortcutItem,
                           completionHandler: @escaping (Bool) -> Void) {
        completionHandler(QuickCaptureShortcut.receive(item))
    }
}

enum QuickCaptureShortcut {
    static let identifier = "com.yeonsik.note.quick-capture"
    private static var pending = false
    private static var notify: (() -> Void)?

    static func receive(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == identifier else { return false }
        pending = true
        notify?()
        return true
    }
    static func take() -> Bool {
        defer { pending = false }
        return pending
    }
    static func install(notify: @escaping () -> Void) {
        self.notify = notify
        let app = UIApplication.shared
        func addCallback(_ object: AnyObject?, _ selector: Selector) {
            guard let object = object, let cls = object_getClass(object),
                  let method = class_getInstanceMethod(ShortcutCallback.self, selector) else { return }
            class_addMethod(cls, selector, method_getImplementation(method), method_getTypeEncoding(method))
        }
        addCallback(app.delegate, #selector(ShortcutCallback.application(_:performActionFor:completionHandler:)))
        for scene in app.connectedScenes {
            addCallback(scene.delegate, #selector(ShortcutCallback.windowScene(_:performActionFor:completionHandler:)))
        }
        app.shortcutItems = [UIApplicationShortcutItem(type: identifier, localizedTitle: "빠른 입력",
            localizedSubtitle: nil, icon: UIApplicationShortcutIcon(type: .compose), userInfo: nil)]
    }
}
