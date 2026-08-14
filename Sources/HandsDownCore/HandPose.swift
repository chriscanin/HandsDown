import CoreGraphics

/// Which hand a pose belongs to, when the detector can tell.
public enum Chirality: String, Sendable, Codable, Equatable {
    case left, right, unknown
}

/// The 21 hand landmarks Vision reports, named the way Vision names them.
///
/// Every point that comes out of the detector is normalized to `0...1` with the
/// origin in the bottom-left corner, which is the same coordinate space the face
/// rectangle uses. That is what lets ``FaceTouch/evaluate(face:hands:tuning:)``
/// compare them without any conversion.
public enum HandJoint: String, CaseIterable, Sendable, Codable, Hashable {
    case wrist
    case thumbCMC, thumbMP, thumbIP, thumbTip
    case indexMCP, indexPIP, indexDIP, indexTip
    case middleMCP, middlePIP, middleDIP, middleTip
    case ringMCP, ringPIP, ringDIP, ringTip
    case littleMCP, littlePIP, littleDIP, littleTip

    /// The joints that actually reach skin when you rub your eye, rest your chin
    /// on a fist, or pick at your face: the fingertips and the joint below each.
    ///
    /// Restricting the check to these keeps a hand that merely passes in front of
    /// the camera near your face from counting -- the wrist and knuckles cross the
    /// face rectangle constantly while typing.
    public static let contactJoints: [HandJoint] = [
        .thumbTip, .indexTip, .middleTip, .ringTip, .littleTip,
        .thumbIP, .indexDIP, .middleDIP, .ringDIP, .littleDIP,
    ]

    /// Bones, as pairs of joints, for drawing the skeleton over the preview.
    public static let bones: [(HandJoint, HandJoint)] = [
        (.wrist, .thumbCMC), (.thumbCMC, .thumbMP), (.thumbMP, .thumbIP), (.thumbIP, .thumbTip),
        (.wrist, .indexMCP), (.indexMCP, .indexPIP), (.indexPIP, .indexDIP), (.indexDIP, .indexTip),
        (.wrist, .middleMCP), (.middleMCP, .middlePIP), (.middlePIP, .middleDIP), (.middleDIP, .middleTip),
        (.wrist, .ringMCP), (.ringMCP, .ringPIP), (.ringPIP, .ringDIP), (.ringDIP, .ringTip),
        (.wrist, .littleMCP), (.littleMCP, .littlePIP), (.littlePIP, .littleDIP), (.littleDIP, .littleTip),
        (.indexMCP, .middleMCP), (.middleMCP, .ringMCP), (.ringMCP, .littleMCP),
    ]
}

/// One landmark: where it is, and how much the detector believes it.
public struct JointPoint: Sendable, Equatable {
    public var location: CGPoint
    public var confidence: Double

    public init(location: CGPoint, confidence: Double) {
        self.location = location
        self.confidence = confidence
    }
}

/// A single detected hand.
public struct HandPose: Sendable, Equatable {
    public var chirality: Chirality
    public var joints: [HandJoint: JointPoint]

    public init(chirality: Chirality = .unknown, joints: [HandJoint: JointPoint]) {
        self.chirality = chirality
        self.joints = joints
    }

    /// The joints worth drawing, filtered by confidence.
    public func confidentJoints(above threshold: Double) -> [HandJoint: CGPoint] {
        joints.compactMapValues { $0.confidence >= threshold ? $0.location : nil }
    }
}
