import AppKit
import SwiftUI

/// The system-wide alert: a borderless, click-through window on every screen that
/// draws a red frame around whatever you are actually doing.
///
/// The point is that the nudge has to reach you in Xcode or a browser, not in an
/// app window you would have to keep visible. So the windows sit at screen-saver
/// level, join every Space, and pass all mouse events through.
@MainActor
final class OverlayController {
    private var windows: [NSWindow] = []
    private var isVisible = false
    private var intensity: Double = 0.8
    private var screenObserver: (any NSObjectProtocol)?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor [weak self] in self?.rebuildWindows() }
        }
    }

    func setIntensity(_ value: Double) {
        guard value != intensity else { return }
        intensity = value
        rebuildWindows()
    }

    func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        isVisible = visible

        if visible {
            if windows.isEmpty { rebuildWindows() }
            for window in windows {
                window.alphaValue = 0
                window.orderFrontRegardless()
            }
            animateAlpha(to: 1, duration: fadeIn)
        } else {
            animateAlpha(to: 0, duration: fadeOut)
            // Order out once the fade has finished. Sleeping is simpler than
            // threading a completion handler through the animation context, and
            // the `isVisible` re-check covers an alert that returns mid-fade.
            let delay = fadeOut + 0.05
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !isVisible else { return }
                for window in windows { window.orderOut(nil) }
            }
        }
    }

    /// Tears everything down, for quit or for a disabled overlay preference.
    func teardown() {
        isVisible = false
        for window in windows { window.orderOut(nil) }
        windows.removeAll()
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
    }

    private let fadeIn: TimeInterval = 0.12
    private let fadeOut: TimeInterval = 0.35

    private func animateAlpha(to value: CGFloat, duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            for window in windows { window.animator().alphaValue = value }
        }
    }

    private func rebuildWindows() {
        for window in windows { window.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            makeWindow(for: screen, showsLabel: screen == NSScreen.main)
        }
        if isVisible {
            for window in windows {
                window.alphaValue = 1
                window.orderFrontRegardless()
            }
        }
    }

    private func makeWindow(for screen: NSScreen, showsLabel: Bool) -> NSWindow {
        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none

        // Two settings decide whether the border survives another app going
        // fullscreen, and both are easy to get subtly wrong.
        //
        // The shielding level sits above the menu bar and above the window level
        // a fullscreen app occupies. `.screenSaver` is not enough: a fullscreen
        // app gets its own Space, and the border ends up behind it.
        //
        // `.fullScreenAuxiliary` looks like the right flag from its name, but it
        // associates a window with *its own app's* fullscreen window. Since the
        // whole point here is covering somebody else's fullscreen app, it does
        // nothing useful and fights `.canJoinAllSpaces`, which is the flag that
        // actually makes the window follow you between Spaces.
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
        ]
        window.setFrame(screen.frame, display: false)

        let hosting = NSHostingView(rootView: AlertBorderView(intensity: intensity, showsLabel: showsLabel))
        hosting.frame = CGRect(origin: .zero, size: screen.frame.size)
        hosting.autoresizingMask = [.width, .height]
        window.contentView = hosting
        window.alphaValue = 0
        return window
    }
}

/// The frame itself. Edges only, so it never hides what you are working on.
struct AlertBorderView: View {
    var intensity: Double
    var showsLabel: Bool

    @State private var pulsing = false

    private var alertRed: Color { Color(red: 1.0, green: 0.22, blue: 0.27) }

    var body: some View {
        ZStack(alignment: .top) {
            border
            if showsLabel { banner.padding(.top, 44) }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .opacity(pulsing ? 1 : 0.45)
        .animation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: pulsing)
        .onAppear { pulsing = true }
    }

    private var border: some View {
        ZStack {
            // Three passes: a wide soft bloom, a mid glow, then a crisp inner line.
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(alertRed.opacity(0.30 * intensity), lineWidth: 46)
                .blur(radius: 22)
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(alertRed.opacity(0.55 * intensity), lineWidth: 18)
                .blur(radius: 6)
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(alertRed.opacity(0.95 * intensity), lineWidth: 4)
        }
    }

    private var banner: some View {
        HStack(spacing: 9) {
            Image(systemName: "hand.raised.slash.fill")
                .font(.system(size: 14, weight: .bold))
            Text("HANDS DOWN")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .kerning(1.6)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(
            Capsule().fill(alertRed.opacity(0.92 * intensity))
                .shadow(color: alertRed.opacity(0.6), radius: 18, y: 2)
        )
    }
}
