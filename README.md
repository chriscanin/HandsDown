<p align="center">
  <img src="Resources/AppIcon.png" width="120" alt="HandsDown">
</p>

<h1 align="center">HandsDown</h1>

<p align="center">
  <strong>Keep your hands down.</strong>
</p>

<p align="center">
  A native macOS app that watches your webcam and frames your whole screen in red<br>
  the moment your hands come up to your face. Put them down and it disappears.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2014+-1d1d1f" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6.0-f05138" alt="Swift 6.0">
  <img src="https://img.shields.io/badge/dependencies-none-3fb950" alt="No dependencies">
  <img src="https://img.shields.io/badge/network_code-none-3fb950" alt="No network code">
  <img src="https://img.shields.io/badge/license-MIT-0969da" alt="MIT">
</p>

---

## Why you might want this

Everyone has their own reason to keep their hands away from their face.

| | |
| --- | --- |
| **Habit reversal** | Nail biting, hair pulling, lip chewing, skin picking. Noticing you've started is the hard part, and that is exactly the part a computer can do for you. |
| **Focus** | Hands on the keyboard, not propping up your chin. |
| **On camera** | Face touching reads badly on calls, streams, and recordings. |
| **Hygiene** | Cold season, or you just handled something you would rather not transfer. |
| **Posture** | Leaning on one fist for eight hours is how you end up with a sore neck. |

HandsDown has no opinion about which of these is yours. It watches, and it tells
you. The whole app is one feedback loop: hand goes up, screen goes red, hand goes
down, screen goes back to normal.

## How it works

```
webcam ──▶ AVCaptureVideoDataOutput ──▶ Vision ──▶ geometry ──▶ hysteresis ──▶ red border
  30fps         frames dropped          face box +      is a fingertip     3 frames on
                  to ~12fps            21 landmarks     inside the face    9 frames off
                                         per hand            box?
```

**1. Capture.** Frames arrive on a private queue at 640×480. Most are dropped on
purpose. Hand-pose detection does not need 30fps to catch a hand travelling to
your face, and ~12fps is the difference between an app you can leave running all
day and one you cannot.

**2. Detect.** A single `VNImageRequestHandler` runs a face-rectangle request and
a hand-pose request over the same frame, producing a face box and up to two hands
of 21 landmarks each, all normalized to the same coordinate space.

**3. Decide.** The face box is grown by a margin, and ten *contact joints* -- the
five fingertips and the joint below each -- are tested against it. Only those ten
count. Your wrist and knuckles cross the face region constantly while you type,
so counting all 21 landmarks makes the app fire nonstop.

**4. Debounce.** Vision drops a landmark for a frame or two routinely, so the raw
per-frame answer flickers. The alert needs **3 consecutive contact frames** to
appear and **9 consecutive clear frames** to go away. The asymmetry is the point:
a border that strobes while your hand hovers at the boundary is worse than no
border at all.

**5. Alert.** A borderless, click-through window on every screen, passing every
mouse event through to whatever is underneath.

<details>
<summary>Getting the border to survive fullscreen apps</summary>

Two specific settings, and both are easy to get subtly wrong.

The window sits at `CGShieldingWindowLevel()`. A fullscreen app gets its own
Space, and `.screenSaver` level ends up behind it.

Its collection behavior is `.canJoinAllSpaces` **without**
`.fullScreenAuxiliary`. That second flag reads like the one you want, but it
associates a window with its *own app's* fullscreen window, which is useless when
the entire point is covering somebody else's. It also fights `.canJoinAllSpaces`,
which is the flag that actually makes the window follow you between Spaces.

</details>

## Two modes, one at a time

**App window** — an ordinary Mac app. Dock icon, a window with the live preview
and every control, no menu bar item.

**Menu bar** — no Dock icon and no window. The whole app lives in a panel hanging
off a status bar icon that shows at a glance whether it is watching, and turns
red while it is alerting.

Menu bar mode is not a cut-down mode. The panel reuses the same section views the
window does, so the preview, the stats and every setting are in both. Switching
is a segmented control, takes effect immediately, and is remembered.

## Privacy

Frames are analyzed in memory and released. Nothing is written to disk, nothing is
uploaded, and **there is no network code anywhere in the project** -- no HTTP
client, no analytics, no crash reporting, nothing to configure or opt out of.

The only things that persist are your settings and a count of how many times the
alert fired, both small JSON blobs in `UserDefaults`. You can read them yourself:

```sh
defaults read com.superapps.HandsDown
```

macOS shows the camera indicator whenever HandsDown is watching, and that is
worth having. It is the one guarantee the system makes that no app is using your
camera quietly, and this one has no business being an exception.

## Install

```sh
git clone https://github.com/chriscanin/HandsDown.git
cd HandsDown
./build.sh
cp -R dist/HandsDown.app /Applications/
open /Applications/HandsDown.app
```

Requires macOS 14 or later and the Xcode command line tools. macOS asks for
camera access on first launch.

`build.sh` signs with a Developer ID certificate if you have one, an Apple
Development certificate otherwise, and falls back to ad-hoc. It always applies
`Resources/HandsDown.entitlements`, which carries
`com.apple.security.device.camera`. Under the hardened runtime macOS refuses
camera access outright without that entitlement and never even shows the prompt.

## Tuning it

Two sliders, and a line underneath that says in plain words what the current pair
actually does, so they are not a couple of unlabeled dials you adjust by
superstition.

**Sensitivity** — how far outside your detected face still counts. At the low end
a fingertip has to land properly inside your face; at the high end a box a third
wider than your face is enough.

**Reaction** — certainty traded against speed, from seven frames of confirmation
before it fires down to one.

**Test the alert** flashes the border for two seconds so the strength slider can
be judged without having to actually touch your face.

**Hand proximity**, under the preview, tracks the nearest fingertip continuously,
so the moment the border fires is never a surprise.

## What it can't do

The detector works on a flat 2D image, so a hand held well in front of your face
reads the same as a hand on your cheek. For a webcam pointed at one seated person
this is rarely wrong, and leaning toward a false positive is the right bias for a
nudge. If it fires more than you want, turn **Sensitivity** down.

It needs to see your face. If you turn far enough away that Vision loses the face
box, there is nothing to measure a hand against, and the status chip says so
rather than pretending.

## Layout

The detection rule is deliberately separated from everything that touches
hardware, so the part that decides when to interrupt you can be tested without a
camera.

| Path | What lives there |
| --- | --- |
| `Sources/HandsDownCore` | Pure logic. Geometry, hysteresis, stats, preview projection, preferences. No AVFoundation, no Vision, no UI. |
| `Sources/HandsDownApp` | Capture session, Vision requests, overlay windows, status item, SwiftUI views. |
| `Tests/HandsDownCoreTests` | 40 tests over the core, using swift-testing. |

`DetectionFrame` is the only thing that crosses from the capture queue to the main
actor, and it is a value type all the way down. No pixel buffer and no Vision
observation ever leaves the queue that produced it, which is what makes the
concurrency story checkable rather than hopeful.

The app owns its lifecycle in AppKit (`main.swift`) rather than using a SwiftUI
`App`. Switching between a Dock app with a window and a status bar app with
neither, at runtime, needs a `Window` scene that will not open itself at launch
and a `MenuBarExtra` that can be inserted and removed on demand, and macOS 14
offers no reliable way to do either. Everything inside the windows is SwiftUI.

```sh
swift test
```

## License

MIT. See [LICENSE](LICENSE).
