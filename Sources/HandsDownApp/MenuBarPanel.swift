import HandsDownCore
import SwiftUI

/// Everything the main window offers, in a status bar panel.
///
/// Menu bar mode is not a cut-down mode -- it is the whole app -- so this reuses
/// the same section views the window uses rather than reimplementing them.
struct MenuBarPanel: View {
    static let width: CGFloat = 328
    static let height: CGFloat = 560

    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    preview
                    WatchButton()
                    Scoreboard()
                    WeekChart()
                    InterfaceSection()
                    DetectionSection()
                    AlertsSection()
                    Divider()
                    footer
                }
                .padding(16)
            }
        }
        .frame(width: Self.width, height: Self.height)
        .environment(model)
    }

    private var header: some View {
        HStack(spacing: 8) {
            StatusChip(status: model.isWatching ? model.frame.status : nil)
            Spacer()
            if model.isWatching, model.frame.analyzedFPS > 0 {
                Text("\(Int(model.frame.analyzedFPS.rounded())) fps")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var preview: some View {
        if model.permission == .authorized {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.black)
                CameraPreviewView(session: model.session, mirrored: model.preferences.mirrorsPreview)
                PoseOverlay(
                    frame: model.frame,
                    mirrored: model.preferences.mirrorsPreview,
                    showsSkeleton: model.preferences.showsSkeleton,
                    minConfidence: model.preferences.tuning.minJointConfidence
                )
                if !model.isWatching {
                    Rectangle().fill(.black.opacity(0.55))
                        .overlay {
                            Image(systemName: "pause.circle.fill")
                                .font(.system(size: 26, weight: .light))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                }
            }
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            VStack(spacing: 8) {
                Text(model.permission == .undetermined
                    ? "HandsDown needs your camera"
                    : "Camera access is turned off")
                    .font(.callout.weight(.medium))
                Text("Frames are analyzed on device and thrown away.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(model.permission == .undetermined ? "Allow Camera Access" : "Open Privacy Settings") {
                    if model.permission == .undetermined {
                        Task { await model.startWatching() }
                    } else {
                        model.openCameraSettings()
                    }
                }
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor)))
        }
    }

    private var footer: some View {
        HStack {
            Button("Switch to Window") { model.presentMainWindow() }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .controlSize(.small)
        .font(.callout)
    }
}
