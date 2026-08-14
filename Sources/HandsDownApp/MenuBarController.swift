import AppKit
import Observation
import SwiftUI

/// The status bar item and its panel, for menu bar mode.
///
/// The item is created and destroyed with the mode rather than merely hidden, so
/// that window mode leaves nothing behind in the menu bar.
@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private let model: AppModel
    private var isTrackingStatus = false

    init(model: AppModel) {
        self.model = model
        super.init()

        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: MenuBarPanel.width, height: MenuBarPanel.height)
        popover.contentViewController = NSHostingController(rootView: MenuBarPanel(model: model))
    }

    func setVisible(_ visible: Bool) {
        if visible {
            guard statusItem == nil else { return }
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.target = self
            item.button?.action = #selector(togglePanel)
            statusItem = item
            startTrackingStatus()
            updateIcon()
        } else {
            popover.performClose(nil)
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
        }
    }

    @objc private func togglePanel() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem?.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
            // Without this the panel opens behind whatever app is frontmost.
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    /// Re-runs `updateIcon` whenever the state it reads changes.
    ///
    /// `withObservationTracking` fires its `onChange` once, so it has to be
    /// re-armed each time. This is the bridge between `@Observable` and an
    /// AppKit control that cannot observe anything by itself.
    private func startTrackingStatus() {
        guard !isTrackingStatus else { return }
        isTrackingStatus = true
        trackStatus()
    }

    private func trackStatus() {
        withObservationTracking {
            updateIcon()
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self, statusItem != nil else { return }
                trackStatus()
            }
        }
    }

    private func updateIcon() {
        guard let button = statusItem?.button else { return }

        let symbol: String
        let alerting = model.isWatching && model.frame.isAlerting
        if !model.isWatching {
            symbol = "eye.slash"
        } else {
            symbol = alerting ? "hand.raised.slash.fill" : "hand.raised"
        }

        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "HandsDown")
        image?.isTemplate = !alerting
        button.image = alerting
            ? image?.withSymbolConfiguration(.init(paletteColors: [.systemRed]))
            : image
        button.toolTip = model.isWatching ? "HandsDown is watching" : "HandsDown is paused"
    }
}
