import AVFoundation
import Foundation
import HandsDownCore
import os

/// Owns the capture session and runs the detector on its frames.
///
/// Every stored property is touched only on `queue` -- the delegate callback
/// arrives there, and `start`/`stop` hop onto it -- with two deliberate
/// exceptions: `session`, which AVFoundation expects the main thread to read when
/// building a preview layer, and `tuning`, which is behind a lock because the
/// sliders change it from the UI. That confinement is what makes the
/// `@unchecked Sendable` conformance true rather than merely convenient.
///
/// Frames leave here only as ``DetectionFrame``, a value type. No pixel buffer
/// ever crosses to the main actor.
final class CaptureEngine: NSObject, @unchecked Sendable {
    enum Failure: LocalizedError {
        case noCamera
        case cannotAddInput
        case cannotAddOutput

        var errorDescription: String? {
            switch self {
            case .noCamera: "No camera found. Plug one in, or check that another app has not taken it over."
            case .cannotAddInput: "macOS would not let HandsDown read from the camera."
            case .cannotAddOutput: "macOS would not let HandsDown receive video frames."
            }
        }
    }

    /// Safe to read from the main actor: AVFoundation's documented split is a
    /// session configured on a private queue with its preview layer on the main
    /// thread.
    let session = AVCaptureSession()

    /// Analyses per second. The camera delivers 30, and hand-pose detection does
    /// not need anywhere near that to catch a hand travelling to your face. This
    /// is the single biggest lever on CPU use for an app meant to run all day.
    private let targetAnalysisRate: Double = 12

    private let queue = DispatchQueue(label: "com.superapps.handsdown.capture", qos: .userInitiated)
    private let output = AVCaptureVideoDataOutput()
    private let detector = VisionDetector()
    private let onFrame: @Sendable (DetectionFrame) -> Void
    private let onFailure: @Sendable (String) -> Void

    private let tuning = OSAllocatedUnfairLock(initialState: DetectionTuning())

    // Capture-queue state.
    private var gate = TouchGate()
    private var isConfigured = false
    private var lastAnalysisTime: CFAbsoluteTime = 0
    private var smoothedFPS: Double = 0

    init(
        onFrame: @escaping @Sendable (DetectionFrame) -> Void,
        onFailure: @escaping @Sendable (String) -> Void
    ) {
        self.onFrame = onFrame
        self.onFailure = onFailure
        super.init()
    }

    func update(tuning newValue: DetectionTuning) {
        tuning.withLock { $0 = newValue }
    }

    func start() {
        queue.async { [self] in
            do {
                try configureIfNeeded()
            } catch {
                onFailure(error.localizedDescription)
                return
            }
            guard !session.isRunning else { return }
            session.startRunning()
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
            gate.reset()
            lastAnalysisTime = 0
            smoothedFPS = 0
            // Hand the UI a blank frame so the preview and the border do not
            // freeze on whatever was happening when watching stopped.
            onFrame(DetectionFrame())
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        else { throw Failure.noCamera }

        let input = try AVCaptureDeviceInput(device: device)

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = session.canSetSessionPreset(.vga640x480) ? .vga640x480 : .medium

        guard session.canAddInput(input) else { throw Failure.cannotAddInput }
        session.addInput(input)

        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { throw Failure.cannotAddOutput }
        session.addOutput(output)

        isConfigured = true
    }
}

extension CaptureEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from _: AVCaptureConnection
    ) {
        let now = CFAbsoluteTimeGetCurrent()
        let elapsed = now - lastAnalysisTime
        guard elapsed >= 1 / targetAnalysisRate else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastAnalysisTime = now

        // Skip the first interval, where `elapsed` is the time since launch.
        if elapsed < 1 {
            let instant = 1 / elapsed
            smoothedFPS = smoothedFPS == 0 ? instant : smoothedFPS * 0.8 + instant * 0.2
        }

        let settings = tuning.withLock { $0 }
        let result = (try? detector.analyze(pixelBuffer: pixelBuffer)) ?? VisionDetector.Result(face: nil, hands: [])
        let reading = FaceTouch.evaluate(face: result.face, hands: result.hands, tuning: settings)
        let transition = gate.update(contact: reading.isContact, tuning: settings)

        onFrame(DetectionFrame(
            face: result.face,
            hands: result.hands,
            reading: reading,
            isAlerting: gate.isAlerting,
            transition: transition,
            sourceSize: CGSize(
                width: CVPixelBufferGetWidth(pixelBuffer),
                height: CVPixelBufferGetHeight(pixelBuffer)
            ),
            analyzedFPS: smoothedFPS
        ))
    }
}
