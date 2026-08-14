import AppKit
import SwiftUI

/// The window mode window. Created lazily and kept alive across closes, so the
/// camera preview layer is not rebuilt every time you reopen it.
@MainActor
final class MainWindowController {
    private var window: NSWindow?
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        window?.orderOut(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "HandsDown"
        window.contentMinSize = NSSize(width: 840, height: 580)
        // Closing must not deallocate it -- `show()` reuses the same instance.
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ContentView().environment(model))

        window.setFrameAutosaveName("HandsDownMainWindow")
        if !window.setFrameUsingName("HandsDownMainWindow") {
            window.center()
        }
        return window
    }
}
