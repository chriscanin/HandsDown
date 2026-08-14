import AVFoundation
import HandsDownCore
import SwiftUI

/// The live camera picture.
///
/// This is the one place AppKit is unavoidable: `AVCaptureVideoPreviewLayer` is
/// still the cheapest way to show camera frames, because it never routes pixels
/// through the app at all.
struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession
    var mirrored: Bool

    func makeNSView(context _: Context) -> PreviewNSView {
        PreviewNSView(session: session)
    }

    func updateNSView(_ view: PreviewNSView, context _: Context) {
        view.setMirrored(mirrored)
    }
}

final class PreviewNSView: NSView {
    private let previewLayer = AVCaptureVideoPreviewLayer()

    init(session: AVCaptureSession) {
        super.init(frame: .zero)
        wantsLayer = true
        layer = CALayer()
        layer?.backgroundColor = NSColor.black.cgColor
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(previewLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        // Without this the layer lags a resize by one animation's worth, which
        // reads as the skeleton sliding off the hands.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds
        CATransaction.commit()
    }

    func setMirrored(_ mirrored: Bool) {
        guard let connection = previewLayer.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = mirrored
    }
}

/// The face box and hand skeletons, drawn over the preview.
///
/// Coordinates come out of Vision normalized against the full camera frame, but
/// the preview is aspect-filled, so ``PreviewProjection`` re-applies the same crop
/// and mirror the layer used.
struct PoseOverlay: View {
    var frame: DetectionFrame
    var mirrored: Bool
    var showsSkeleton: Bool
    var minConfidence: Double

    private var isAlerting: Bool { frame.isAlerting }

    var body: some View {
        Canvas { context, size in
            let projection = PreviewProjection(
                viewSize: size,
                sourceSize: frame.sourceSize,
                mirrored: mirrored
            )
            guard projection.isValid else { return }

            if let face = frame.face {
                let rect = projection.rect(face)
                context.stroke(
                    Path(roundedRect: rect, cornerRadius: 14, style: .continuous),
                    with: .color(isAlerting ? .red : .green.opacity(0.75)),
                    lineWidth: 2
                )
            }

            guard showsSkeleton else { return }
            for hand in frame.hands {
                draw(hand: hand, in: &context, projection: projection)
            }
        }
        .allowsHitTesting(false)
    }

    private func draw(hand: HandPose, in context: inout GraphicsContext, projection: PreviewProjection) {
        let points = hand.confidentJoints(above: minConfidence)
        let boneColor: Color = isAlerting ? .red.opacity(0.9) : .cyan.opacity(0.8)

        var bones = Path()
        for (start, end) in HandJoint.bones {
            guard let a = points[start], let b = points[end] else { continue }
            bones.move(to: projection.point(a))
            bones.addLine(to: projection.point(b))
        }
        context.stroke(bones, with: .color(boneColor), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        for (joint, location) in points {
            // The joints that actually decide the alert are drawn larger, so what
            // the detector is looking at is visible rather than implied.
            let isContactJoint = HandJoint.contactJoints.contains(joint)
            let radius: CGFloat = isContactJoint ? 4 : 2.5
            let center = projection.point(location)
            let dot = Path(ellipseIn: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            context.fill(dot, with: .color(isContactJoint ? boneColor : boneColor.opacity(0.5)))
        }
    }
}
