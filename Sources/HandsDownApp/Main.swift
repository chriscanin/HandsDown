import AppKit

// An AppKit entry point rather than a SwiftUI `App`.
//
// The app has to switch between being a Dock app with a window and being a
// status bar app with neither, at runtime, from a preference. SwiftUI's scene
// lifecycle gives no reliable way to keep a `Window` scene from opening at
// launch on macOS 14, or to insert and remove a `MenuBarExtra` on demand, so the
// windows and the status item are managed directly. The views inside them are
// still SwiftUI.
let application = NSApplication.shared
let controller = AppDelegate()
application.delegate = controller
application.run()
