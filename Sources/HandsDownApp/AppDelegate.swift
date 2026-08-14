import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private lazy var windowController = MainWindowController(model: model)
    private lazy var menuBarController = MenuBarController(model: model)

    func applicationDidFinishLaunching(_: Notification) {
        MainMenu.install()
        model.attach(windowController: windowController, menuBar: menuBarController)
        model.onLaunch()
    }

    /// Closing the window must not quit: in window mode the Dock icon brings it
    /// back, and watching carries on either way.
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { false }

    /// Clicking the Dock icon reopens the window.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        model.presentMainWindow()
        return true
    }

    func applicationWillTerminate(_: Notification) {
        model.flush()
    }
}
