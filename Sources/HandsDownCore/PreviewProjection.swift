import CoreGraphics

/// Maps Vision's normalized coordinates onto the on-screen preview.
///
/// The preview is aspect-filled, so part of the camera frame is cropped away, and
/// the skeleton has to be cropped and offset by exactly the same amount or the
/// landmarks drift off your fingers. Doing that here -- rather than leaning on
/// `AVCaptureVideoPreviewLayer`'s converters -- keeps the math testable and
/// keeps the drawing code a plain SwiftUI `Canvas`.
public struct PreviewProjection: Sendable, Equatable {
    /// Size of the view the preview is drawn into.
    public var viewSize: CGSize

    /// Pixel size of the camera frame.
    public var sourceSize: CGSize

    /// Whether the preview is flipped horizontally, which it is by default so the
    /// picture behaves like a mirror.
    public var mirrored: Bool

    public init(viewSize: CGSize, sourceSize: CGSize, mirrored: Bool) {
        self.viewSize = viewSize
        self.sourceSize = sourceSize
        self.mirrored = mirrored
    }

    public var isValid: Bool {
        viewSize.width > 0 && viewSize.height > 0 && sourceSize.width > 0 && sourceSize.height > 0
    }

    /// The source frame's on-screen size and origin under aspect-fill. The origin
    /// is negative on the cropped axis.
    public var filledFrame: CGRect {
        guard isValid else { return .zero }
        let scale = max(viewSize.width / sourceSize.width, viewSize.height / sourceSize.height)
        let size = CGSize(width: sourceSize.width * scale, height: sourceSize.height * scale)
        return CGRect(
            x: (viewSize.width - size.width) / 2,
            y: (viewSize.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
    }

    /// Vision point (normalized, origin bottom-left) to view point (origin top-left).
    public func point(_ p: CGPoint) -> CGPoint {
        let frame = filledFrame
        let x = mirrored ? 1 - p.x : p.x
        return CGPoint(
            x: frame.minX + x * frame.width,
            y: frame.minY + (1 - p.y) * frame.height
        )
    }

    /// Vision rect to view rect. Mirroring flips it about the vertical axis, so
    /// the corners have to be re-derived rather than just translated.
    public func rect(_ r: CGRect) -> CGRect {
        let a = point(CGPoint(x: r.minX, y: r.minY))
        let b = point(CGPoint(x: r.maxX, y: r.maxY))
        return CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }
}
