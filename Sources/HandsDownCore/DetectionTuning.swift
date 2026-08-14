import Foundation

/// The numbers the detector actually runs on.
///
/// These are deliberately separate from ``Preferences``: the UI exposes two
/// friendly 0-to-1 sliders, and ``Preferences/tuning`` turns those into the
/// frame counts and margins used here. Tests drive this struct directly.
public struct DetectionTuning: Sendable, Codable, Equatable {
    /// How far outside the detected face rectangle still counts as "at the face",
    /// as a fraction of the face's width and height.
    ///
    /// `0` means the fingertip has to land inside the face box. `0.3` grows the
    /// box by 30% so a hand hovering just off your cheek still counts. Negative
    /// values shrink it, for people who rest their chin on their hands on purpose.
    public var faceMargin: Double

    /// Vision landmark confidence below which a joint is ignored.
    public var minJointConfidence: Double

    /// How far away, relative to the face box, still registers on the proximity
    /// meter. Only affects the "getting close" readout, never the alert itself.
    public var reachFactor: Double

    /// Consecutive contact frames required before the alert fires.
    public var framesToTrigger: Int

    /// Consecutive clear frames required before the alert goes away. Larger than
    /// `framesToTrigger` on purpose -- it stops the border strobing while your
    /// hand hovers right at the boundary.
    public var framesToClear: Int

    public init(
        faceMargin: Double = 0.14,
        minJointConfidence: Double = 0.4,
        reachFactor: Double = 0.9,
        framesToTrigger: Int = 3,
        framesToClear: Int = 9
    ) {
        self.faceMargin = faceMargin
        self.minJointConfidence = minJointConfidence
        self.reachFactor = reachFactor
        self.framesToTrigger = framesToTrigger
        self.framesToClear = framesToClear
    }
}

/// Everything the user can change, persisted as JSON in `UserDefaults`.
public struct Preferences: Sendable, Codable, Equatable {
    /// 0 = only a real overlap counts, 1 = a hand anywhere near your face counts.
    public var sensitivity: Double

    /// 0 = wait and be sure, 1 = flag it the instant a fingertip arrives.
    public var reactionSpeed: Double

    public var showsOverlay: Bool
    public var playsSound: Bool
    public var showsSkeleton: Bool
    public var mirrorsPreview: Bool
    public var startsWatchingOnLaunch: Bool

    /// Opacity of the screen-edge border, 0.2...1.
    public var overlayIntensity: Double

    /// Dock app or status bar app. Never both.
    public var interfaceMode: InterfaceMode

    public init(
        sensitivity: Double = 0.5,
        reactionSpeed: Double = 0.5,
        showsOverlay: Bool = true,
        playsSound: Bool = true,
        showsSkeleton: Bool = true,
        mirrorsPreview: Bool = true,
        startsWatchingOnLaunch: Bool = true,
        overlayIntensity: Double = 0.8,
        interfaceMode: InterfaceMode = .window
    ) {
        self.sensitivity = sensitivity
        self.reactionSpeed = reactionSpeed
        self.showsOverlay = showsOverlay
        self.playsSound = playsSound
        self.showsSkeleton = showsSkeleton
        self.mirrorsPreview = mirrorsPreview
        self.startsWatchingOnLaunch = startsWatchingOnLaunch
        self.overlayIntensity = overlayIntensity
        self.interfaceMode = interfaceMode
    }

    /// The two sliders, expanded into detector settings.
    public var tuning: DetectionTuning {
        let s = sensitivity.clamped(to: 0 ... 1)
        let r = reactionSpeed.clamped(to: 0 ... 1)
        return DetectionTuning(
            faceMargin: lerp(-0.06, 0.34, s),
            minJointConfidence: lerp(0.55, 0.3, s),
            framesToTrigger: Int((lerp(7, 1, r)).rounded()),
            framesToClear: Int((lerp(18, 4, r)).rounded())
        )
    }

    /// Decodes from JSON, falling back to defaults for anything missing so that
    /// adding a preference in a later version does not wipe the stored ones.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Preferences()
        sensitivity = try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? d.sensitivity
        reactionSpeed = try c.decodeIfPresent(Double.self, forKey: .reactionSpeed) ?? d.reactionSpeed
        showsOverlay = try c.decodeIfPresent(Bool.self, forKey: .showsOverlay) ?? d.showsOverlay
        playsSound = try c.decodeIfPresent(Bool.self, forKey: .playsSound) ?? d.playsSound
        showsSkeleton = try c.decodeIfPresent(Bool.self, forKey: .showsSkeleton) ?? d.showsSkeleton
        mirrorsPreview = try c.decodeIfPresent(Bool.self, forKey: .mirrorsPreview) ?? d.mirrorsPreview
        startsWatchingOnLaunch = try c.decodeIfPresent(Bool.self, forKey: .startsWatchingOnLaunch)
            ?? d.startsWatchingOnLaunch
        overlayIntensity = try c.decodeIfPresent(Double.self, forKey: .overlayIntensity) ?? d.overlayIntensity
        interfaceMode = try c.decodeIfPresent(InterfaceMode.self, forKey: .interfaceMode) ?? d.interfaceMode
    }
}

func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
