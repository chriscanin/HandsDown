/// Turns a noisy per-frame boolean into a stable alert with hysteresis.
///
/// Vision drops a hand for a frame or two all the time -- a fingertip crosses the
/// edge of the face box, a joint dips below the confidence floor. Reacting to raw
/// frames makes the border strobe, which is worse than useless as a nudge. So the
/// alert needs `framesToTrigger` consecutive contact frames to turn on and a
/// larger `framesToClear` run of clear frames to turn back off.
public struct TouchGate: Sendable, Equatable {
    public enum Transition: Sendable, Equatable {
        case began
        case ended
    }

    public private(set) var isAlerting = false
    private var contactStreak = 0
    private var clearStreak = 0

    public init() {}

    /// Feeds one frame in. Returns a transition exactly once per episode, which is
    /// what the app counts and what plays the sound.
    @discardableResult
    public mutating func update(contact: Bool, tuning: DetectionTuning) -> Transition? {
        if contact {
            contactStreak += 1
            clearStreak = 0
        } else {
            clearStreak += 1
            contactStreak = 0
        }

        if !isAlerting, contactStreak >= max(1, tuning.framesToTrigger) {
            isAlerting = true
            return .began
        }
        if isAlerting, clearStreak >= max(1, tuning.framesToClear) {
            isAlerting = false
            return .ended
        }
        return nil
    }

    /// Clears the alert without waiting, for when watching is paused or the camera
    /// stops. Reports `.ended` if that actually turned an alert off.
    @discardableResult
    public mutating func reset() -> Transition? {
        let wasAlerting = isAlerting
        isAlerting = false
        contactStreak = 0
        clearStreak = 0
        return wasAlerting ? .ended : nil
    }
}
