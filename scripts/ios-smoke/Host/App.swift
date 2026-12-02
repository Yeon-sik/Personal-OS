import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        if Bundle.main.bundleIdentifier == "com.yeonsik.smokehost" {
            let files = FileManager.default
            do {
                let documents = try files.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                let folder = documents.appendingPathComponent("Parity Vault", isDirectory: true)
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
                let marker = folder.appendingPathComponent("Parity fixture.txt")
                try "Local iOS test folder".write(to: marker, atomically: true, encoding: .utf8)
            } catch {
                fatalError("Could not prepare the simulator Files fixture: \(error)")
            }
        }
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIViewController()
        window?.makeKeyAndVisible()
        return true
    }
}
