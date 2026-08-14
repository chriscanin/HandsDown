import CoreGraphics
import Foundation
import HandsDownCore
import Testing

/// A face square in the middle of the frame, in Vision's normalized space.
private let face = CGRect(x: 0.35, y: 0.35, width: 0.3, height: 0.3)

private func hand(_ placements: [HandJoint: CGPoint], confidence: Double = 0.9) -> HandPose {
    HandPose(joints: placements.mapValues { JointPoint(location: $0, confidence: confidence) })
}

@Suite("Face touch geometry")
struct FaceTouchAnalyzerTests {
    @Test("A fingertip inside the face box is contact")
    func fingertipInsideCounts() {
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: CGPoint(x: 0.5, y: 0.5)])],
            tuning: DetectionTuning(faceMargin: 0)
        )
        #expect(reading.isContact)
        #expect(reading.closestJoint == .indexTip)
        #expect(reading.proximity == 1)
    }

    @Test("A hand resting on the keyboard is not contact")
    func handBelowIsClear() {
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: CGPoint(x: 0.5, y: 0.05)])],
            tuning: DetectionTuning(faceMargin: 0)
        )
        #expect(!reading.isContact)
        #expect(reading.proximity < 1)
    }

    @Test("The margin decides whether a near miss counts")
    func marginExpandsTheBox() {
        // 0.02 below the bottom edge of a 0.3-tall face: 10% of the height.
        let nearMiss = CGPoint(x: 0.5, y: 0.33)

        let strict = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: nearMiss])],
            tuning: DetectionTuning(faceMargin: 0)
        )
        let forgiving = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: nearMiss])],
            tuning: DetectionTuning(faceMargin: 0.2)
        )

        #expect(!strict.isContact)
        #expect(forgiving.isContact)
    }

    @Test("A negative margin requires a deeper overlap")
    func negativeMarginShrinksTheBox() {
        let justInside = CGPoint(x: 0.5, y: 0.36)
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: justInside])],
            tuning: DetectionTuning(faceMargin: -0.2)
        )
        #expect(!reading.isContact)
    }

    @Test("Only contact joints trigger, so a wrist crossing the face does not")
    func wristIsIgnored() {
        // Wrist dead centre, every fingertip well clear: typing with your hands
        // raised should not read as touching your face.
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [hand([
                .wrist: CGPoint(x: 0.5, y: 0.5),
                .indexMCP: CGPoint(x: 0.5, y: 0.48),
                .indexTip: CGPoint(x: 0.5, y: 0.05),
            ])],
            tuning: DetectionTuning(faceMargin: 0)
        )
        #expect(!reading.isContact)
        #expect(reading.closestJoint == .indexTip)
    }

    @Test("Low-confidence joints are ignored")
    func confidenceFloorApplies() {
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [hand([.indexTip: CGPoint(x: 0.5, y: 0.5)], confidence: 0.2)],
            tuning: DetectionTuning(minJointConfidence: 0.5)
        )
        #expect(!reading.isContact)
        #expect(reading == .idle)
    }

    @Test("No face or no hands reads as idle")
    func missingInputsAreIdle() {
        let noFace = FaceTouch.evaluate(
            face: nil,
            hands: [hand([.indexTip: CGPoint(x: 0.5, y: 0.5)])],
            tuning: DetectionTuning()
        )
        let noHands = FaceTouch.evaluate(face: face, hands: [], tuning: DetectionTuning())
        #expect(noFace == .idle)
        #expect(noHands == .idle)
    }

    @Test("The nearest of two hands wins")
    func picksTheClosestHand() {
        let reading = FaceTouch.evaluate(
            face: face,
            hands: [
                hand([.indexTip: CGPoint(x: 0.5, y: 0.05)]),
                hand([.thumbTip: CGPoint(x: 0.5, y: 0.5)]),
            ],
            tuning: DetectionTuning(faceMargin: 0)
        )
        #expect(reading.isContact)
        #expect(reading.closestJoint == .thumbTip)
    }

    @Test("Proximity rises as the hand approaches")
    func proximityIsMonotonic() {
        let tuning = DetectionTuning(faceMargin: 0)
        let readings = [0.05, 0.15, 0.25, 0.34].map { y in
            FaceTouch.evaluate(
                face: face,
                hands: [hand([.indexTip: CGPoint(x: 0.5, y: y)])],
                tuning: tuning
            ).proximity
        }
        #expect(readings == readings.sorted())
        #expect(readings.allSatisfy { (0 ... 1).contains($0) })
    }
}

@Suite("Rectangle distance")
struct RectDistanceTests {
    @Test("Inside is zero, outside is the gap to the nearest edge")
    func distances() {
        let rect = CGRect(x: 0, y: 0, width: 1, height: 1)
        #expect(rect.distance(to: CGPoint(x: 0.5, y: 0.5)) == 0)
        #expect(rect.distance(to: CGPoint(x: 1.5, y: 0.5)).isApproximately(0.5))
        // Diagonal corner: 3-4-5 triangle scaled down.
        #expect(rect.distance(to: CGPoint(x: 1.3, y: 1.4)).isApproximately(0.5))
    }
}

extension Double {
    func isApproximately(_ other: Double, tolerance: Double = 1e-9) -> Bool {
        abs(self - other) <= tolerance
    }
}
