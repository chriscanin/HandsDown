import CoreGraphics
import Foundation
import HandsDownCore
import Testing

@Suite("Preview projection")
struct PreviewProjectionTests {
    @Test("A matching aspect ratio fills the view exactly")
    func matchingAspect() {
        let projection = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: false
        )
        #expect(projection.filledFrame == CGRect(x: 0, y: 0, width: 400, height: 300))
        #expect(projection.point(CGPoint(x: 0.5, y: 0.5)) == CGPoint(x: 200, y: 150))
    }

    @Test("Vision's bottom-left origin is flipped for the view")
    func flipsVertically() {
        let projection = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: false
        )
        // y = 1 is the top of the Vision frame, which is y = 0 on screen.
        #expect(projection.point(CGPoint(x: 0, y: 1)) == CGPoint(x: 0, y: 0))
        #expect(projection.point(CGPoint(x: 1, y: 0)) == CGPoint(x: 400, y: 300))
    }

    @Test("Aspect fill crops the wider axis symmetrically")
    func cropsOverflow() {
        let projection = PreviewProjection(
            viewSize: CGSize(width: 400, height: 400),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: false
        )
        let filled = projection.filledFrame
        #expect(filled.height == 400)
        #expect(abs(filled.width - 533.333) < 0.01)
        // Equal amounts fall off each side, so the centre stays centred.
        #expect(abs(filled.minX + filled.maxX - 400) < 0.001)
        #expect(abs(projection.point(CGPoint(x: 0.5, y: 0.5)).x - 200) < 0.001)
    }

    @Test("Mirroring reflects points about the vertical centre")
    func mirroring() {
        let plain = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: false
        )
        let mirrored = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: true
        )
        let point = CGPoint(x: 0.2, y: 0.7)
        #expect(plain.point(point).x + mirrored.point(point).x == 400)
        #expect(plain.point(point).y == mirrored.point(point).y)
    }

    @Test("A mirrored rectangle keeps its size and stays upright")
    func mirroredRect() {
        let projection = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: CGSize(width: 640, height: 480),
            mirrored: true
        )
        let rect = projection.rect(CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        #expect(rect == CGRect(x: 100, y: 75, width: 200, height: 150))
    }

    @Test("A zero-sized source is rejected instead of dividing by zero")
    func degenerateSizes() {
        let projection = PreviewProjection(
            viewSize: CGSize(width: 400, height: 300),
            sourceSize: .zero,
            mirrored: false
        )
        #expect(!projection.isValid)
        #expect(projection.filledFrame == .zero)
    }
}
