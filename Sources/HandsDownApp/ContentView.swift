import HandsDownCore
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 0) {
            previewSide
            Divider()
            ControlPanel()
                .frame(width: 306)
        }
        .frame(minWidth: 840, minHeight: 580)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var previewSide: some View {
        VStack(spacing: 14) {
            preview
            ApproachMeter(
                proximity: model.isWatching ? model.frame.reading.proximity : 0,
                isAlerting: model.frame.isAlerting
            )
            footer
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black)

            if model.permission == .authorized {
                CameraPreviewView(session: model.session, mirrored: model.preferences.mirrorsPreview)
                PoseOverlay(
                    frame: model.frame,
                    mirrored: model.preferences.mirrorsPreview,
                    showsSkeleton: model.preferences.showsSkeleton,
                    minConfidence: model.preferences.tuning.minJointConfidence
                )
            } else {
                PermissionPlaceholder()
            }

            // The permission panel is its own explanation; stacking the paused
            // scrim on top of it just buries the button that fixes things.
            if !model.isWatching, model.permission == .authorized {
                Rectangle()
                    .fill(.black.opacity(0.55))
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "pause.circle.fill")
                                .font(.system(size: 40, weight: .light))
                            Text("Not watching")
                                .font(.headline)
                        }
                        .foregroundStyle(.white.opacity(0.85))
                    }
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(alignment: .topLeading) {
            StatusChip(status: model.isWatching ? model.frame.status : nil)
                .padding(14)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(model.frame.isAlerting ? Color.red : Color.black.opacity(0.15), lineWidth: 2)
                .animation(.easeOut(duration: 0.15), value: model.frame.isAlerting)
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            } else {
                Label {
                    Text(model.isWatching ? "Nothing is recorded or saved" : "Camera is off")
                } icon: {
                    Image(systemName: "lock.fill")
                }
                .foregroundStyle(.secondary)
            }

            Spacer()

            if model.isWatching, model.frame.analyzedFPS > 0 {
                Text("\(Int(model.frame.analyzedFPS.rounded())) fps analyzed")
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.caption)
    }
}

/// The one-line verdict, over the top-left of the preview.
struct StatusChip: View {
    var status: DetectionFrame.Status?

    private var appearance: (text: String, symbol: String, color: Color) {
        guard let status else { return ("Paused", "pause.fill", .gray) }
        return switch status {
        case .noFace: ("No face in frame", "person.slash", .gray)
        case .clear: ("Hands down", "checkmark", .green)
        case .closing: ("Getting close", "hand.raised", .yellow)
        case .touching: ("Touching your face", "hand.raised.slash.fill", .red)
        }
    }

    var body: some View {
        let look = appearance
        HStack(spacing: 6) {
            Image(systemName: look.symbol)
                .font(.system(size: 11, weight: .bold))
            Text(look.text)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Capsule().fill(look.color.opacity(0.9)))
        .animation(.easeOut(duration: 0.18), value: look.text)
    }
}

/// How close the nearest fingertip is to the face box. Deliberately separate from
/// the alert: it shows the detector working continuously, so the moment the
/// border fires is never a surprise.
struct ApproachMeter: View {
    var proximity: Double
    var isAlerting: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Hand proximity")
                Spacer()
                Text("\(Int((proximity * 100).rounded()))%")
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(
                            colors: [.green, .yellow, .red],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: max(0, min(1, proximity)) * geo.size.width)
                        .animation(.easeOut(duration: 0.12), value: proximity)
                }
            }
            .frame(height: 8)
        }
        .opacity(isAlerting ? 1 : 0.9)
    }
}

struct PermissionPlaceholder: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "video.slash.fill")
                .font(.system(size: 38, weight: .light))
            Text(model.permission == .undetermined
                ? "HandsDown needs your camera"
                : "Camera access is turned off")
                .font(.headline)
            Text("Frames are analyzed on device and thrown away. Nothing is written to disk and nothing is sent anywhere.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 320)

            if model.permission == .undetermined {
                Button("Allow Camera Access") {
                    Task { await model.startWatching() }
                }
            } else {
                Button("Open Privacy Settings") { model.openCameraSettings() }
            }
        }
        .foregroundStyle(.white)
        .padding(24)
    }
}
