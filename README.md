<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="HandsDown icon">
</p>

# HandsDown

A native macOS app that watches your webcam and puts a red border around your
entire screen the moment your hand reaches your face. Put your hand down and it
disappears.

It is for anyone trying to stop touching their face, picking at their skin, or
biting their nails while they work. The alert has to reach you inside whatever
app you are actually using, so it draws over everything rather than in a window
you would have to keep visible.

Pure Swift. AVFoundation for capture, Vision for detection, SwiftUI and AppKit
for the interface. No dependencies, no network code, no telemetry. MIT licensed.

## How it works

```
webcam ──▶ AVCaptureVideoDataOutput ──▶ Vision ──▶ geometry ──▶ hysteresis ──▶ red border
   30fps        (frames dropped            face box       is a fingertip     3 frames on,
                 to ~12fps)              + 21 hand       inside the face     9 frames off
                                          landmarks           box?
```

1. **Capture.** Frames arrive on a private queue at 640x480. Most are dropped on
   purpose: hand-pose detection does not need 30fps to catch a hand travelling to
   your face, and ~12fps is the difference between an app you can leave running
   all day and one you cannot.
2. **Detect.** One `VNImageRequestHandler` runs a face-rectangle request and a
   hand-pose request over the same frame, giving a face box and up to two hands
   of 21 landmarks each, all normalized to the same coordinate space.
3. **Decide.** The face box is grown by a margin, and the ten *contact joints*
   (the five fingertips and the joint below each) are checked against it. Only
   those ten count, because your wrist and knuckles cross the face region
   constantly while you type.
4. **Debounce.** Vision drops a landmark for a frame or two all the time, so the
   raw per-frame answer flickers. The alert needs three consecutive contact
   frames to appear and nine consecutive clear frames to go away. Asymmetric on
   purpose: a border that strobes while your hand hovers at the boundary is worse
   than no border at all.
5. **Alert.** A borderless, click-through window on every screen that passes
   every mouse event through to whatever is underneath.

   Getting it to survive another app going fullscreen takes two specific
   settings. The window sits at `CGShieldingWindowLevel()`, because a fullscreen
   app gets its own Space and `.screenSaver` ends up behind it. And its
   collection behavior is `.canJoinAllSpaces` **without** `.fullScreenAuxiliary`
   -- that flag reads like the one you want, but it associates a window with its
   *own app's* fullscreen window, which is useless when the whole point is
   covering somebody else's, and it fights the flag that actually works.

## What it does not do

Frames are analyzed in memory and released. Nothing is written to disk, nothing
is uploaded, and there is no network code in the project at all. The only things
that persist are your settings and a count of how many times the alert fired,
both small JSON blobs in `UserDefaults`.

The detector also works on a flat 2D image, so a hand held well in front of your
face reads the same as a hand on your cheek. For a webcam pointed at one seated
person this is rarely wrong, and erring toward a false positive is the right bias
for a habit-breaking nudge. If it fires too often, turn **Sensitivity** down --
at the low end a fingertip has to land properly inside your face, not near it.

## Install

```sh
git clone https://github.com/SuperAppsLLC/HandsDown.git
cd HandsDown
./build.sh
cp -R dist/HandsDown.app /Applications/
open /Applications/HandsDown.app
```

Requires macOS 14+ and the Xcode command line tools. macOS will ask for camera
access on first launch.

`build.sh` signs with a Developer ID certificate if you have one, an Apple
Development certificate otherwise, and falls back to ad-hoc. It always applies
`Resources/HandsDown.entitlements`, which contains
`com.apple.security.device.camera` -- under the hardened runtime, macOS refuses
camera access outright without it and never even shows the prompt.

## Two modes, one at a time

**App window** is an ordinary Mac app: Dock icon, a window with the live preview,
no menu bar item.

**Menu bar** has no Dock icon and no window. The whole app -- preview, stats and
every setting -- lives in a panel hanging off a status bar icon that shows at a
glance whether it is watching, and turns red while it is alerting.

The switch is a segmented control in the Mode section, it takes effect
immediately, and it is remembered. Menu bar mode is not a cut-down mode: the
panel reuses the same section views the window does, so nothing is missing from
either one.

The app launches as `LSUIElement` and promotes itself to a regular app when
window mode is selected, rather than the other way round, so menu bar mode does
not flash a Dock icon on every launch.

## Using it

- **Start Watching** turns the camera on. The camera light comes on with it.
- In window mode, closing the window leaves it watching; the Dock icon reopens it.
- **Test the alert** flashes the border for two seconds, so the strength slider
  can be judged without having to touch your face.
- **Sensitivity** sets how far outside your detected face still counts, from a
  box tighter than your face to one a third wider.
- **Reaction** trades certainty for speed: from seven frames of confirmation
  before it fires down to one.
- The line under the sliders spells out in words what the current pair actually
  does, so the settings are not two unlabeled dials you tune by superstition.
- **Hand proximity** under the preview tracks the nearest fingertip continuously,
  so the moment the border fires is never a surprise.

## Layout

The detection rule is deliberately separated from everything that touches
hardware, so the part that decides when to interrupt you can be tested without a
camera.

| Path | What lives there |
| --- | --- |
| `Sources/HandsDownCore` | Pure logic. Geometry, hysteresis, stats, preview projection, preferences. No AVFoundation, no Vision, no UI. |
| `Sources/HandsDownApp` | Capture session, Vision requests, overlay windows, SwiftUI views. |
| `Tests/HandsDownCoreTests` | 40 tests over the core, using swift-testing. |

The app owns its lifecycle in AppKit (`main.swift`) rather than using a SwiftUI
`App`. Switching between a Dock app with a window and a status bar app with
neither, at runtime, needs a `Window` scene that does not open itself at launch
and a `MenuBarExtra` that can be inserted and removed on demand, and macOS 14
offers no reliable way to do either. The views inside are still SwiftUI.

`DetectionFrame` is the only thing that crosses from the capture queue to the
main actor, and it is a value type all the way down. No pixel buffer or Vision
observation ever leaves the queue that produced it, which is what makes the
concurrency story checkable rather than hopeful.

```sh
swift test
```

## License

MIT. See [LICENSE](LICENSE).
