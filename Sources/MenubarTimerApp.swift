import AppKit

@main
@MainActor
final class MenubarTimerApp: NSObject, NSApplicationDelegate {
    private var menuBar: MenuBar?

    static func main() {
        let app = NSApplication.shared
        let delegate = MenubarTimerApp()
        app.delegate = delegate
        // The application holds its delegate weakly.
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBar()
    }
}
