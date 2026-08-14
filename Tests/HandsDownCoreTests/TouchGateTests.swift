import HandsDownCore
import Testing

@Suite("Alert hysteresis")
struct TouchGateTests {
    private let tuning = DetectionTuning(framesToTrigger: 3, framesToClear: 5)

    @Test("The alert waits for a run of contact frames")
    func requiresConsecutiveFrames() {
        var gate = TouchGate()
        #expect(gate.update(contact: true, tuning: tuning) == nil)
        #expect(gate.update(contact: true, tuning: tuning) == nil)
        #expect(!gate.isAlerting)
        #expect(gate.update(contact: true, tuning: tuning) == .began)
        #expect(gate.isAlerting)
    }

    @Test("One dropped frame restarts the run")
    func aGapResetsTheStreak() {
        var gate = TouchGate()
        gate.update(contact: true, tuning: tuning)
        gate.update(contact: true, tuning: tuning)
        gate.update(contact: false, tuning: tuning)
        gate.update(contact: true, tuning: tuning)
        gate.update(contact: true, tuning: tuning)
        #expect(!gate.isAlerting)
        #expect(gate.update(contact: true, tuning: tuning) == .began)
    }

    @Test("Clearing takes longer than triggering, so the border cannot strobe")
    func clearingIsSlower() {
        var gate = TouchGate()
        for _ in 0 ..< 3 { gate.update(contact: true, tuning: tuning) }
        #expect(gate.isAlerting)

        // A hand hovering right at the boundary flickers in and out. Four clear
        // frames is not enough, and a single contact frame resets the count.
        for _ in 0 ..< 4 { #expect(gate.update(contact: false, tuning: tuning) == nil) }
        #expect(gate.isAlerting)
        gate.update(contact: true, tuning: tuning)
        for _ in 0 ..< 4 { gate.update(contact: false, tuning: tuning) }
        #expect(gate.isAlerting)
        #expect(gate.update(contact: false, tuning: tuning) == .ended)
        #expect(!gate.isAlerting)
    }

    @Test("Transitions fire once per episode")
    func transitionsAreEdgeTriggered() {
        var gate = TouchGate()
        for _ in 0 ..< 3 { gate.update(contact: true, tuning: tuning) }
        for _ in 0 ..< 10 {
            #expect(gate.update(contact: true, tuning: tuning) == nil)
        }
        #expect(gate.isAlerting)
    }

    @Test("Reset clears an active alert and reports it")
    func resetReportsEnded() {
        var gate = TouchGate()
        for _ in 0 ..< 3 { gate.update(contact: true, tuning: tuning) }
        #expect(gate.reset() == .ended)
        #expect(!gate.isAlerting)
        #expect(gate.reset() == nil)
    }

    @Test("A zero frame threshold still needs one frame")
    func degenerateThresholds() {
        var gate = TouchGate()
        let instant = DetectionTuning(framesToTrigger: 0, framesToClear: 0)
        #expect(gate.update(contact: true, tuning: instant) == .began)
        #expect(gate.update(contact: false, tuning: instant) == .ended)
    }
}
