import AVFoundation
import AppKit
import HandsDownCore
import Observation
import SwiftUI

enum CameraPermission: Sendable, Equatable {
    case undetermined
    case authorized
    case denied
    case restricted

    static var current: CameraPermission {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .denied: .denied
        case .restricted: .restricted
        default: .undetermined
        }
    }

    /// Prompts on first run; afterwards macOS answers from the stored decision
    /// without showing anything.
    static func request() async -> CameraPermission {
        if case .undetermined = current {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        return current
    }
}

/// The single piece of shared state the UI reads.
///
/// It sits on the main actor and owns the two side-effecting pieces -- the
/// capture engine and the overlay windows -- so that the views stay declarative
/// and every state change lands in one place.
@MainActor
@Observable
final class AppModel {
    private(set) var frame = DetectionFrame()
    private(set) var stats: StatsTracker
    private(set) var isWatching = false
    private(set) var permission: CameraPermission = .current
    private(set) var errorMessage: String?

    var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            PersistentStore.save(preferences, key: PersistentStore.Key.preferences)
            engine.update(tuning: preferences.tuning)
            overlay.setIntensity(preferences.overlayIntensity)
            if !preferences.showsOverlay { overlay.setVisible(false) }
            else if frame.isAlerting { overlay.setVisible(true) }
            if preferences.interfaceMode != oldValue.interfaceMode { applyInterfaceMode() }
        }
    }

    // Presentation is owned by AppKit controllers; the delegate holds them.
    private weak var windowController: MainWindowController?
    private weak var menuBar: MenuBarController?

    private let overlay = OverlayController()

    // Built on first use so the closures can capture `self`, and kept out of the
    // observation graph -- the UI observes `frame`, never the engine.
    @ObservationIgnored private lazy var engine = CaptureEngine(
        onFrame: { [weak self] frame in
            Task { @MainActor in self?.apply(frame) }
        },
        onFailure: { [weak self] message in
            Task { @MainActor in
                self?.errorMessage = message
                self?.stopWatching()
            }
        }
    )

    init() {
        preferences = PersistentStore.load(Preferences.self, key: PersistentStore.Key.preferences) ?? Preferences()
        stats = PersistentStore.load(StatsTracker.self, key: PersistentStore.Key.stats) ?? StatsTracker()
        overlay.setIntensity(preferences.overlayIntensity)
    }

    /// The session backing the live preview. Read on the main thread only, which
    /// is what `AVCaptureVideoPreviewLayer` wants.
    var session: AVCaptureSession { engine.session }

    var todaysTouches: Int { stats.count(on: DayKey(Date())) }

    func attach(windowController: MainWindowController, menuBar: MenuBarController) {
        self.windowController = windowController
        self.menuBar = menuBar
    }

    func onLaunch() {
        permission = .current
        applyInterfaceMode()
        if preferences.startsWatchingOnLaunch {
            Task { await startWatching() }
        }
    }

    /// Puts the app into exactly one of its two presentations.
    ///
    /// The ordering matters in both directions: drop the presentation being left
    /// before adopting the new one, or you get a Dock icon and a status item at
    /// the same time for a frame.
    private func applyInterfaceMode() {
        switch preferences.interfaceMode {
        case .window:
            menuBar?.setVisible(false)
            NSApp.setActivationPolicy(.regular)
            windowController?.show()
        case .menuBar:
            windowController?.hide()
            NSApp.setActivationPolicy(.accessory)
            menuBar?.setVisible(true)
        }
    }

    /// Brings the window forward, switching modes first if the app is currently
    /// living in the menu bar.
    func presentMainWindow() {
        if preferences.interfaceMode == .window {
            windowController?.show()
        } else {
            preferences.interfaceMode = .window
        }
    }

    /// Shows the border for a couple of seconds so the strength slider can be
    /// judged without having to touch your face.
    func flashAlertPreview() {
        overlay.setVisible(true)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !frame.isAlerting else { return }
            overlay.setVisible(false)
        }
    }

    func startWatching() async {
        guard !isWatching else { return }
        permission = await CameraPermission.request()
        guard permission == .authorized else { return }

        errorMessage = nil
        engine.update(tuning: preferences.tuning)
        engine.start()
        isWatching = true
        stats.startWatching(at: Date())
    }

    func stopWatching() {
        guard isWatching else { return }
        engine.stop()
        isWatching = false
        stats.stopWatching(at: Date())
        persistStats()
        overlay.setVisible(false)
        frame = DetectionFrame()
    }

    func toggleWatching() {
        if isWatching { stopWatching() } else { Task { await startWatching() } }
    }

    func openCameraSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Called on quit so a long clean run is not lost.
    func flush() {
        if isWatching { stats.stopWatching(at: Date()) }
        persistStats()
        overlay.teardown()
    }

    private func apply(_ newFrame: DetectionFrame) {
        frame = newFrame

        guard let transition = newFrame.transition else { return }
        switch transition {
        case .began:
            stats.recordTouch(at: Date())
            persistStats()
            if preferences.showsOverlay { overlay.setVisible(true) }
            if preferences.playsSound { AlertSound.play() }
        case .ended:
            overlay.setVisible(false)
        }
    }

    private func persistStats() {
        PersistentStore.save(stats, key: PersistentStore.Key.stats)
    }
}

/// A short system sound on the leading edge of a touch. One per episode -- the
/// hysteresis in ``TouchGate`` already guarantees that -- so no cooldown is needed.
@MainActor
enum AlertSound {
    private static let sound = NSSound(named: "Funk")

    static func play() {
        guard let sound else { return NSSound.beep() }
        sound.stop()
        sound.play()
    }
}
