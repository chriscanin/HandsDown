import HandsDownCore
import SwiftUI

/// The right-hand column: the one big button, the counters, and the sliders that
/// decide how twitchy the detector is.
struct ControlPanel: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                WatchButton()
                Scoreboard()
                WeekChart()
                InterfaceSection()
                DetectionSection()
                AlertsSection()
            }
            .padding(20)
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}

struct WatchButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.toggleWatching()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: model.isWatching ? "pause.fill" : "eye.fill")
                Text(model.isWatching ? "Pause Watching" : "Start Watching")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(model.isWatching ? .gray : .accentColor)
        .controlSize(.large)
    }
}

struct Scoreboard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // Ticks once a second so the clean run counts up while you sit still.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 10) {
                StatTile(
                    title: "Today",
                    value: "\(model.todaysTouches)",
                    caption: model.todaysTouches == 1 ? "touch" : "touches",
                    tint: model.todaysTouches == 0 ? .green : .orange
                )
                StatTile(
                    title: "Clean run",
                    value: model.stats.cleanRun(asOf: context.date).clockString,
                    caption: "best \(model.stats.bestCleanRun(asOf: context.date).clockString)",
                    tint: .green
                )
            }
        }
    }
}

struct WeekChart: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let today = DayKey(Date())
        let days = model.stats.recentDays(7, endingOn: today)
        let peak = max(days.map(\.count).max() ?? 0, 1)

        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Last 7 days")
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days) { entry in
                    VStack(spacing: 5) {
                        Text(entry.count == 0 ? " " : "\(entry.count)")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(entry.day == today ? Color.accentColor : Color.accentColor.opacity(0.45))
                            .frame(height: max(3, CGFloat(entry.count) / CGFloat(peak) * 58))
                        Text(Self.weekdayInitial(for: entry.day))
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 92, alignment: .bottom)
        }
    }

    private static func weekdayInitial(for day: DayKey) -> String {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let index = calendar.component(.weekday, from: day.date(in: calendar)) - 1
        return symbols.indices.contains(index) ? symbols[index] : ""
    }
}

struct InterfaceSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Mode")
            Picker("Mode", selection: $model.preferences.interfaceMode) {
                ForEach(InterfaceMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Text(model.preferences.interfaceMode.explanation)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct DetectionSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Detection")

            LabeledSlider(
                title: "Sensitivity",
                value: $model.preferences.sensitivity,
                low: "Contact only",
                high: "Anywhere near"
            )
            LabeledSlider(
                title: "Reaction",
                value: $model.preferences.reactionSpeed,
                low: "Be sure",
                high: "Instant"
            )

            Text(explanation)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Says in words what the two sliders just did, so the settings are not a
    /// pair of unlabeled dials you tune by superstition.
    private var explanation: String {
        let tuning = model.preferences.tuning
        let margin = Int((tuning.faceMargin * 100).rounded())
        let frames = tuning.framesToTrigger
        let unit = frames == 1 ? "frame" : "frames"
        let box = margin >= 0 ? "\(margin)% wider than" : "\(-margin)% tighter than"
        return "Alerts after \(frames) \(unit) with a fingertip inside a box \(box) your detected face."
    }
}

struct AlertsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Alerts")
            Toggle("Red border on every screen", isOn: $model.preferences.showsOverlay)
            if model.preferences.showsOverlay {
                LabeledSlider(
                    title: "Border strength",
                    value: $model.preferences.overlayIntensity,
                    low: "Subtle",
                    high: "Loud"
                )
                Button("Test the alert") { model.flashAlertPreview() }
                    .controlSize(.small)
            }
            Toggle("Play a sound", isOn: $model.preferences.playsSound)

            Divider().padding(.vertical, 4)

            SectionLabel("Preview")
            Toggle("Mirror the camera", isOn: $model.preferences.mirrorsPreview)
            Toggle("Show hand skeleton", isOn: $model.preferences.showsSkeleton)
            Toggle("Start watching on launch", isOn: $model.preferences.startsWatchingOnLaunch)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .font(.callout)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .kerning(0.8)
            .foregroundStyle(.secondary)
    }
}

struct StatTile: View {
    var title: String
    var value: String
    var caption: String
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .kerning(0.6)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }
}

struct LabeledSlider: View {
    var title: String
    @Binding var value: Double
    var low: String
    var high: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.callout)
            Slider(value: $value, in: 0 ... 1)
                .controlSize(.small)
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.system(size: 9))
            .foregroundStyle(.tertiary)
        }
    }
}
