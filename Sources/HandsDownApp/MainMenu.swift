import AppKit

/// Builds the menu bar for window mode.
///
/// A SwiftUI `App` would supply this for free, but the app owns its lifecycle in
/// order to switch presentation modes, so the standard items have to be built by
/// hand. Without them Command-Q would not quit.
@MainActor
enum MainMenu {
    static func install() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        appItem.submenu = applicationMenu()
        mainMenu.addItem(appItem)

        let windowItem = NSMenuItem()
        let windowMenu = windowMenu()
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    private static func applicationMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(
            withTitle: "About HandsDown",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        menu.addItem(.separator())

        let hide = menu.addItem(
            withTitle: "Hide HandsDown",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        hide.target = NSApp

        let hideOthers = menu.addItem(
            withTitle: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        hideOthers.target = NSApp

        menu.addItem(.separator())

        let quit = menu.addItem(
            withTitle: "Quit HandsDown",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.target = NSApp

        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: "Window")
        menu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        menu.addItem(
            withTitle: "Zoom",
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Close",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        return menu
    }
}
