import Foundation
import HandsDownCore
import Testing

@Suite("Preferences")
struct PreferencesTests {
    @Test("Turning sensitivity up widens the face box")
    func sensitivityWidensTheBox() {
        let low = Preferences(sensitivity: 0).tuning
        let mid = Preferences(sensitivity: 0.5).tuning
        let high = Preferences(sensitivity: 1).tuning

        #expect(low.faceMargin < mid.faceMargin)
        #expect(mid.faceMargin < high.faceMargin)
        // The strictest setting demands a real overlap.
        #expect(low.faceMargin < 0)
    }

    @Test("Turning reaction up shortens both frame thresholds")
    func reactionShortensThresholds() {
        let slow = Preferences(reactionSpeed: 0).tuning
        let fast = Preferences(reactionSpeed: 1).tuning

        #expect(fast.framesToTrigger < slow.framesToTrigger)
        #expect(fast.framesToClear < slow.framesToClear)
        #expect(fast.framesToTrigger >= 1)
    }

    @Test("Clearing always takes longer than triggering, at every setting")
    func clearingAlwaysLags() {
        // This is the property that keeps the border from strobing, so it has to
        // hold across the whole slider range, not just at the default.
        for step in 0 ... 10 {
            let tuning = Preferences(reactionSpeed: Double(step) / 10).tuning
            #expect(tuning.framesToClear > tuning.framesToTrigger)
        }
    }

    @Test("Slider values outside the range are clamped, not extrapolated")
    func clampsOutOfRangeInput() {
        #expect(Preferences(sensitivity: 5).tuning.faceMargin == Preferences(sensitivity: 1).tuning.faceMargin)
        #expect(Preferences(sensitivity: -3).tuning.faceMargin == Preferences(sensitivity: 0).tuning.faceMargin)
    }

    @Test("Preferences saved by an older version still load")
    func decodingToleratesMissingKeys() throws {
        // A stored blob from a build that predates the overlay settings.
        let json = Data(#"{"sensitivity":0.8,"playsSound":false}"#.utf8)
        let restored = try JSONDecoder().decode(Preferences.self, from: json)

        #expect(restored.sensitivity == 0.8)
        #expect(!restored.playsSound)
        // Everything absent falls back to the default rather than failing to decode.
        #expect(restored.showsOverlay == Preferences().showsOverlay)
        #expect(restored.reactionSpeed == Preferences().reactionSpeed)
        // Saved before interface modes existed, so it opens as a window app.
        #expect(restored.interfaceMode == .window)
    }

    @Test("The chosen interface mode is remembered")
    func interfaceModeRoundTrips() throws {
        let stored = Preferences(interfaceMode: .menuBar)
        let restored = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(stored))
        #expect(restored.interfaceMode == .menuBar)
    }

    @Test("Interface modes are exclusive and both are offered")
    func interfaceModesAreExclusive() {
        #expect(InterfaceMode.allCases.count == 2)
        #expect(InterfaceMode.window != InterfaceMode.menuBar)
        #expect(InterfaceMode.allCases.allSatisfy { !$0.title.isEmpty && !$0.explanation.isEmpty })
    }

    @Test("Preferences round-trip")
    func codableRoundTrip() throws {
        let original = Preferences(
            sensitivity: 0.3,
            reactionSpeed: 0.9,
            showsOverlay: false,
            playsSound: false,
            showsSkeleton: false,
            mirrorsPreview: false,
            startsWatchingOnLaunch: false,
            overlayIntensity: 0.25
        )
        let restored = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(original))
        #expect(restored == original)
    }
}
