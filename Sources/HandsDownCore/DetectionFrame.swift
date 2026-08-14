import CoreGraphics
import Foundation

/// One analyzed frame, handed from the capture queue to the main actor.
///
/// Everything in here is a value type, which is the whole point: it is the only
/// thing that crosses the boundary between the camera queue and the UI. No pixel
/// buffers, no Vision observations, nothing that needs a lock.
public struct DetectionFrame: Sendable, Equatable {
    /// Largest detected face, normalized with the origin bottom-left.
    public var face: CGRect?
    public var hands: [HandPose]
    public var reading: FaceTouch.Reading

    /// The debounced state, after ``TouchGate``.
    public var isAlerting: Bool

    /// Set only on the frame where the alert flipped.
    public var transition: TouchGate.Transition?

    /// Pixel dimensions of the camera frame, needed to lay the overlay out over
    /// an aspect-filled preview.
    public var sourceSize: CGSize

    /// Frames per second actually analyzed, which is lower than the camera's rate
    /// because the detector deliberately drops frames it is too busy for.
    public var analyzedFPS: Double

    public init(
        face: CGRect? = nil,
        hands: [HandPose] = [],
        reading: FaceTouch.Reading = .idle,
        isAlerting: Bool = false,
        transition: TouchGate.Transition? = nil,
        sourceSize: CGSize = .zero,
        analyzedFPS: Double = 0
    ) {
        self.face = face
        self.hands = hands
        self.reading = reading
        self.isAlerting = isAlerting
        self.transition = transition
        self.sourceSize = sourceSize
        self.analyzedFPS = analyzedFPS
    }

    /// What the status chip says.
    public var status: Status {
        if isAlerting { return .touching }
        if face == nil { return .noFace }
        if hands.isEmpty { return .clear }
        return reading.proximity > 0.55 ? .closing : .clear
    }

    public enum Status: Sendable, Equatable {
        case noFace
        case clear
        case closing
        case touching
    }
}
