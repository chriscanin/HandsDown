import AppKit
import HandsDownCore
import SwiftUI

@main
struct HandsDownApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("HandsDown", id: WindowID.main) {
            ContentView()
                .environment(model)
                .onAppear {
                    delegate.model = model
                    model.onLaunch()
                }
        }
        .defaultSize(width: 900, height: 620)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra {
            MenuBarContent(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
    }
}

enum WindowID {
    static let main = "main"
}

/// Keeps the app alive with its window closed -- watching from the menu bar is
/// the normal way to run it -- and makes sure a long clean run is saved on quit.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?

    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { false }

    func applicationWillTerminate(_: Notification) {
        model?.flush()
    }
}

struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        Image(systemName: symbol)
    }

    private var symbol: String {
        if !model.isWatching { return "eye.slash" }
        return model.frame.isAlerting ? "hand.raised.slash.fill" : "hand.raised"
    }
}

struct MenuBarContent: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(headline)

        if model.isWatching {
            Text("Today: \(model.todaysTouches) \(model.todaysTouches == 1 ? "touch" : "touches")")
            Text("Clean run: \(model.stats.cleanRun(asOf: Date()).clockString)")
        }

        Divider()

        Button(model.isWatching ? "Pause Watching" : "Start Watching") {
            model.toggleWatching()
        }
        .keyboardShortcut("p")

        Button("Open HandsDown") {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: WindowID.main)
        }

        Divider()

        Button("Quit HandsDown") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var headline: String {
        guard model.isWatching else { return "Not watching" }
        return switch model.frame.status {
        case .touching: "Hands down!"
        case .closing: "Getting close"
        case .noFace: "No face in frame"
        case .clear: "Watching, hands are down"
        }
    }
}
