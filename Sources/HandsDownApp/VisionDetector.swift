import CoreVideo
import Foundation
import HandsDownCore
import Vision

/// The Vision half: pixels in, plain value types out.
///
/// Nothing above this type knows Vision exists, which is what lets the detection
/// rule itself live in `HandsDownCore` and be unit tested without a camera.
///
/// Not thread safe. `CaptureEngine` owns the only instance and touches it only on
/// its capture queue.
final class VisionDetector {
    private let faceRequest = VNDetectFaceRectanglesRequest()
    private let handRequest = VNDetectHumanHandPoseRequest()

    init(maximumHandCount: Int = 2) {
        handRequest.maximumHandCount = maximumHandCount
    }

    struct Result {
        var face: CGRect?
        var hands: [HandPose]
    }

    /// Runs both requests over one frame. The face rectangle and the hand
    /// landmarks come back in the same normalized, bottom-left-origin space, so
    /// they can be compared directly.
    func analyze(pixelBuffer: CVPixelBuffer) throws -> Result {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        try handler.perform([faceRequest, handRequest])

        let faces = faceRequest.results ?? []
        // The person at the keyboard is the biggest face in frame.
        let face = faces.max { $0.boundingBox.area < $1.boundingBox.area }?.boundingBox

        let hands = (handRequest.results ?? []).map(Self.pose(from:))
        return Result(face: face, hands: hands)
    }

    private static func pose(from observation: VNHumanHandPoseObservation) -> HandPose {
        var joints: [HandJoint: JointPoint] = [:]
        if let recognized = try? observation.recognizedPoints(.all) {
            for (visionName, joint) in jointMap {
                guard let point = recognized[visionName] else { continue }
                joints[joint] = JointPoint(
                    location: CGPoint(x: point.location.x, y: point.location.y),
                    confidence: Double(point.confidence)
                )
            }
        }

        // Qualified: Vision ships its own `Chirality` in the newer Swift API.
        let chirality: HandsDownCore.Chirality = switch observation.chirality {
        case .left: .left
        case .right: .right
        default: .unknown
        }

        return HandPose(chirality: chirality, joints: joints)
    }

    private static let jointMap: [(VNHumanHandPoseObservation.JointName, HandJoint)] = [
        (.wrist, .wrist),
        (.thumbCMC, .thumbCMC), (.thumbMP, .thumbMP), (.thumbIP, .thumbIP), (.thumbTip, .thumbTip),
        (.indexMCP, .indexMCP), (.indexPIP, .indexPIP), (.indexDIP, .indexDIP), (.indexTip, .indexTip),
        (.middleMCP, .middleMCP), (.middlePIP, .middlePIP), (.middleDIP, .middleDIP), (.middleTip, .middleTip),
        (.ringMCP, .ringMCP), (.ringPIP, .ringPIP), (.ringDIP, .ringDIP), (.ringTip, .ringTip),
        (.littleMCP, .littleMCP), (.littlePIP, .littlePIP), (.littleDIP, .littleDIP), (.littleTip, .littleTip),
    ]
}

private extension CGRect {
    var area: CGFloat { width * height }
}
