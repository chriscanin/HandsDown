import CoreGraphics
import Foundation

/// The geometry half of the app: given a face rectangle and some hands, decide
/// whether a fingertip is on the face.
///
/// This is pure and synchronous on purpose. It has no idea Vision exists, which
/// is why the whole detection rule is covered by unit tests that never open a
/// camera.
public enum FaceTouch {
    /// What one frame says.
    public struct Reading: Sendable, Equatable {
        /// A contact joint landed inside the (margin-adjusted) face rectangle.
        public var isContact: Bool

        /// `0` when hands are far away, `1` at contact. Drives the approach meter
        /// in the UI, never the alert.
        public var proximity: Double

        /// Which joint came closest, shown in the HUD so the behavior is legible.
        public var closestJoint: HandJoint?

        /// Normalized distance from that joint to the face box, `0` on contact.
        public var distance: Double

        public static let idle = Reading(isContact: false, proximity: 0, closestJoint: nil, distance: .infinity)

        public init(isContact: Bool, proximity: Double, closestJoint: HandJoint?, distance: Double) {
            self.isContact = isContact
            self.proximity = proximity
            self.closestJoint = closestJoint
            self.distance = distance
        }
    }

    /// Evaluates a single frame.
    ///
    /// - Parameters:
    ///   - face: the largest detected face, normalized, origin bottom-left.
    ///   - hands: detected hands in the same coordinate space.
    ///   - tuning: margins and confidence floor.
    ///
    /// Both inputs are 2D projections, so a hand held well in front of your face
    /// reads the same as a hand on your cheek. In practice that is fine for a
    /// webcam pointed at one seated person, and erring toward a false positive is
    /// the right bias for a habit-breaking nudge.
    public static func evaluate(face: CGRect?, hands: [HandPose], tuning: DetectionTuning) -> Reading {
        guard let face, face.width > 0, face.height > 0, !hands.isEmpty else { return .idle }

        // Negative insets grow the rectangle.
        let target = face.insetBy(
            dx: -face.width * tuning.faceMargin,
            dy: -face.height * tuning.faceMargin
        )
        guard target.width > 0, target.height > 0 else { return .idle }

        var shortest = Double.infinity
        var closest: HandJoint?

        for hand in hands {
            for joint in HandJoint.contactJoints {
                guard let point = hand.joints[joint],
                      point.confidence >= tuning.minJointConfidence else { continue }
                let distance = target.distance(to: point.location)
                if distance < shortest {
                    shortest = distance
                    closest = joint
                }
            }
        }

        guard shortest.isFinite else { return .idle }

        let reach = max(target.width, target.height) * tuning.reachFactor
        let proximity = reach > 0 ? (1 - shortest / reach).clamped(to: 0 ... 1) : (shortest == 0 ? 1 : 0)

        return Reading(
            isContact: shortest <= 0,
            proximity: proximity,
            closestJoint: closest,
            distance: shortest
        )
    }
}

public extension CGRect {
    /// Shortest distance from a point to this rectangle, `0` when the point is inside.
    func distance(to point: CGPoint) -> Double {
        let dx = Swift.max(minX - point.x, 0, point.x - maxX)
        let dy = Swift.max(minY - point.y, 0, point.y - maxY)
        return Double(hypot(dx, dy))
    }
}
